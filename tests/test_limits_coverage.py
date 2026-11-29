"""The limits verdict says what it did not check, and names the row it quotes.

Measured on master 0bb1d8c7 (Product's probes, 2026-11-29): a unity formula
at the midpoint of every cone 6 row plus Li2O 0.50, SrO 0.40 and PbO 0.30
gave no warning, no deviation and a "high" limits confidence. The limits
table has no row for any of those three oxides, and the check skipped them
without a word. Through the public entry a lithium carbonate recipe showed
Li2O as a bare number and said nothing about it.

Also on master: a cone judged against a stand-in row (cone 05 against cone
04's numbers) produced "typical cone 05 range (0.15-0.4)", quoting cone 04's
figures under a cone that has no row of its own.
"""

import json
from unittest.mock import patch

import pytest

from core.chemistry.umf import (
    UMFAnalyzer,
    calculate_umf,
    get_limit_formulas,
    limit_deviations,
)
from openglaze_cli import main as cli_main
from openglaze_mcp import handle_tool_call

NEPHELINE = "Nepheline Syenite 40, Silica 10, Whiting 20, Kaolin 30"
LITHIUM = "Nepheline Syenite 30, Lithium Carbonate 10, Silica 10, Whiting 20, Kaolin 30"
TRACE = 0.05  # the figure built to; the Lab may name another


def _midpoint_formula(cone: str = "6") -> dict:
    """Every row oxide at the middle of its window; the alkalis split 60/40."""
    umf = {}
    for oxide, (lo, hi) in get_limit_formulas(cone).items():
        mid = round((lo + hi) / 2, 4)
        if oxide == "KNaO":
            umf["K2O"] = round(mid * 0.6, 4)
            umf["Na2O"] = round(mid - umf["K2O"], 4)
        else:
            umf[oxide] = mid
    return umf


MIDPOINT = _midpoint_formula()


def _unchecked_note(warnings: list[str]) -> str:
    notes = [w for w in warnings if "not checked" in w]
    assert len(notes) == 1, warnings
    return notes[0]


@pytest.fixture
def plant(monkeypatch):
    """Analyse a unity formula as if a recipe had produced it."""

    def _plant(umf: dict):
        monkeypatch.setattr(
            UMFAnalyzer, "_normalize_to_fluxes", lambda self, moles: dict(umf)
        )
        return calculate_umf(NEPHELINE, cone="6")

    return _plant


# --- an oxide the table has no row for is named, and caps the rating --------


def test_no_note_and_a_high_rating_when_every_oxide_has_a_row(plant):
    result = plant(MIDPOINT)

    assert result.limit_warnings == []
    assert result.confidence == {"surface": "high", "limits": "high", "overall": "high"}
    assert result.unchecked_oxides == {}
    assert result.to_dict()["unchecked_oxides"] == {}


@pytest.mark.parametrize(
    "oxide, amount, note",
    [
        ("Li2O", 0.50, "Li2O (0.50)"),
        ("SrO", 0.40, "SrO (0.40)"),
        ("PbO", 0.30, "PbO (0.30)"),
    ],
)
def test_an_oxide_with_no_row_is_named_and_caps_the_rating(plant, oxide, amount, note):
    result = plant({**MIDPOINT, oxide: amount})

    assert result.limit_warnings == [
        f"{note} is in this glaze but has no row in the limits table, "
        "so it was not checked."
    ]
    assert result.confidence == {
        "surface": "high",
        "limits": "medium",
        "overall": "medium",
    }
    assert result.unchecked_oxides == {oxide: amount}
    assert result.to_dict()["unchecked_oxides"] == {oxide: amount}


def test_several_unchecked_oxides_share_one_note(plant):
    result = plant({**MIDPOINT, "Li2O": 0.50, "SrO": 0.40, "PbO": 0.30})

    assert result.limit_warnings == [
        "Li2O (0.50), SrO (0.40) and PbO (0.30) are in this glaze but have no row "
        "in the limits table, so they were not checked."
    ]
    assert result.confidence["limits"] == "medium"
    assert list(result.unchecked_oxides) == ["Li2O", "SrO", "PbO"]


def test_control_alumina_above_its_window_still_warns_and_rates_low(plant):
    umf = {**MIDPOINT, "Al2O3": 0.88}
    result = plant(umf)

    assert result.limit_warnings == [
        "Al2O3 (0.88) is above the typical cone 6 range (0.25-0.5). Many classic "
        "glazes intentionally exceed these ranges — this is informational only.",
        "Al₂O₃ (0.88) is above typical. High-alumina glazes like Shino intentionally "
        "use this range. Firing test required.",
    ]
    assert len(limit_deviations(umf, get_limit_formulas("6"))) == 1
    assert result.confidence["limits"] == "low"
    assert result.confidence["overall"] == "low"
    assert result.unchecked_oxides == {}


def test_an_unchecked_oxide_does_not_hide_a_range_failure(plant):
    result = plant({**MIDPOINT, "Al2O3": 0.88, "Li2O": 0.50})

    assert result.confidence["limits"] == "low"
    assert _unchecked_note(result.limit_warnings).startswith("Li2O (0.50)")


@pytest.mark.parametrize("amount, reported", [(TRACE, False), (TRACE + 0.0001, True)])
def test_the_trace_decides_whether_an_oxide_is_reported(plant, amount, reported):
    result = plant({**MIDPOINT, "Li2O": amount})

    assert bool(result.unchecked_oxides) is reported
    assert any("not checked" in w for w in result.limit_warnings) is reported


def test_the_trace_is_the_stated_number():
    from core.chemistry.umf import UNCHECKED_OXIDE_TRACE

    assert UNCHECKED_OXIDE_TRACE == TRACE


def test_the_alkalis_are_covered_by_the_combined_row():
    from core.chemistry.umf import unchecked_oxides

    limits = get_limit_formulas("6")

    assert unchecked_oxides({"K2O": 0.2, "Na2O": 0.1, "Li2O": 0.1}, limits) == {
        "Li2O": 0.1
    }
    assert (
        unchecked_oxides({"K2O": 0.2, "Na2O": 0.1, "SrO": 0.0, "Fe2O3": 0.01}, limits)
        == {}
    )
    assert list(unchecked_oxides({"Li2O": 0.1, "SrO": 0.4}, limits)) == ["SrO", "Li2O"]


# --- every surface carries the same note -------------------------------------


def _lithium_result():
    result = calculate_umf(LITHIUM, cone="6")
    assert result.success, result.error
    return result


LITHIUM_NOTE = (
    "Li2O (0.23) is in this glaze but has no row in the limits table, "
    "so it was not checked."
)


def _assert_carries_the_note(payload: dict, library) -> None:
    """A surface's reply names Li2O in its own text and carries the field."""
    assert _unchecked_note(payload["limit_warnings"]) == LITHIUM_NOTE
    assert payload["unchecked_oxides"] == {"Li2O": library.umf_formula["Li2O"]}
    assert payload["confidence"]["limits"] != "high"
    assert payload["limit_warnings"] == library.limit_warnings
    assert payload["confidence"] == library.confidence


def test_public_calculate_carries_the_note_for_the_lithium_carbonate_recipe():
    result = _lithium_result()
    li2o = result.umf_formula["Li2O"]

    assert li2o > TRACE
    assert _unchecked_note(result.limit_warnings) == LITHIUM_NOTE
    assert LITHIUM_NOTE.startswith(f"Li2O ({li2o:.2f})")
    assert result.unchecked_oxides == {"Li2O": li2o}
    assert result.confidence["limits"] != "high"


def test_mcp_reply_carries_the_same_note():
    library = _lithium_result()
    reply = handle_tool_call("analyze_glaze_recipe", {"recipe": LITHIUM, "cone": "6"})

    _assert_carries_the_note(reply, library)


def test_cli_prints_the_same_note(capsys):
    library = _lithium_result()
    cli_main(["umf", "--recipe", LITHIUM, "--cone", "6"])

    _assert_carries_the_note(json.loads(capsys.readouterr().out), library)


@pytest.fixture
def app(test_db_path):
    with patch.dict(
        "os.environ",
        {
            "DATABASE_PATH": test_db_path,
            "AI_PROVIDER": "lmstudio",
            "LM_STUDIO_URL": "http://127.0.0.1:9/v1",
            "LM_STUDIO_MODEL": "test-model",
        },
    ):
        from server import create_app

        return create_app({"mode": "personal", "database": {"path": test_db_path}})


@pytest.fixture
def client(app):
    # The rate limiter is one process-global bucket per client address shared
    # with every other test file; this file gets its own address.
    with patch.dict("os.environ", {"TRUSTED_PROXY": "127.0.0.1"}):
        test_client = app.test_client()
        test_client.environ_base["HTTP_X_FORWARDED_FOR"] = "10.42.0.142"
        yield test_client


def test_web_route_carries_the_same_note(client):
    resp = client.post(
        "/api/glazes",
        data=json.dumps(
            {
                "name": "Lithium test",
                "family": "Test",
                "hex": "#000000",
                "recipe": LITHIUM,
            }
        ),
        content_type="application/json",
    )
    assert resp.status_code == 201, resp.data
    library = _lithium_result()

    body = client.get(
        f"/api/glazes/{json.loads(resp.data)['id']}/umf?cone=6"
    ).get_json()

    _assert_carries_the_note(body, library)


# --- a warning that quotes a stand-in row names the row ---------------------


def test_a_clamped_row_is_named_in_the_warning():
    result = calculate_umf(NEPHELINE, cone="05")

    assert result.limits_source == "clamp:cone_04"
    assert result.limit_warnings[0] == (
        "Al2O3 (0.88) is above the cone 04 range (0.15-0.4), used for cone 05. "
        "Many classic glazes intentionally exceed these ranges — this is "
        "informational only."
    )


def test_a_midpoint_row_is_named_in_the_warning():
    result = calculate_umf(NEPHELINE, cone="4")

    assert result.limits_source == "midpoint:cone_3+cone_5"
    assert result.limit_warnings[0].startswith(
        "Al2O3 (0.88) is above the midpoint of the cone 3 and cone 5 ranges ("
    )
    assert "), used for cone 4. Many classic glazes" in result.limit_warnings[0]


# Cones with no limits row of their own: clamped to an end row, or a midpoint.
STAND_IN_CONES = ["022", "06", "05.5", "5.5", "05", "12"]


@pytest.mark.parametrize("cone", STAND_IN_CONES)
def test_no_warning_quotes_a_stand_in_under_the_cones_own_name(cone):
    result = calculate_umf(NEPHELINE, cone=cone)

    assert result.limits_source != f"cone_{result.cone}"  # the premise
    quoted = [w for w in result.limit_warnings if " range (" in w or " ranges (" in w]
    assert quoted, result.limit_warnings
    for warning in quoted:
        assert f"typical cone {result.cone} range" not in warning
        assert f", used for cone {result.cone}." in warning


@pytest.mark.parametrize(
    "cone, surface, first",
    [
        (
            "6",
            "high",
            "Al2O3 (0.88) is above the typical cone 6 range (0.25-0.5). Many "
            "classic glazes intentionally exceed these ranges — this is "
            "informational only.",
        ),
        (
            "10",
            "low",
            "Al2O3 (0.88) is above the typical cone 10 range (0.2-0.6). Many "
            "classic glazes intentionally exceed these ranges — this is "
            "informational only.",
        ),
    ],
)
def test_a_cone_with_its_own_row_reads_as_before(cone, surface, first):
    result = calculate_umf(NEPHELINE, cone=cone)

    assert result.limits_source == f"cone_{cone}"
    assert result.limit_warnings == [
        first,
        "Al₂O₃ (0.88) is above typical. High-alumina glazes like Shino "
        "intentionally use this range. Firing test required.",
    ]
    assert result.confidence == {"surface": surface, "limits": "low", "overall": "low"}
