"""Both cone-reading web routes agree with the command line for the same glaze.

Measured on master 5e327ec3: `GET /api/glazes/<name>/umf?cone=04` turned "04"
into 4 (mid-fire, satin) where `python -m openglaze_cli umf --cone 04` said
glossy, and cone 4 silently took the cone-10 ranges. The routes now pass the
cone through as written and the one reader (`core.chemistry.cones`) reads it
on every surface.
"""

import json
import subprocess
import sys
from pathlib import Path
from unittest.mock import patch

import pytest

ROOT = Path(__file__).resolve().parents[1]
DEAD_AI = "http://127.0.0.1:9/v1"  # nothing listens on port 9

# SiO2:Al2O3 4.04: glossy at cone 04, satin at cone 4 and 10.
BASE_RECIPE = "Nepheline Syenite 40, Silica 10, Whiting 20, Kaolin 30"
TOP_RECIPE = "Custer Feldspar 32, Silica 8, Whiting 15, EPK 35, Dolomite 10"
# CaO over 0.7: pinholing shows at cone 04 and not at cone 10.
HIGH_CALCIUM = "Whiting 40, Nepheline Syenite 30, Silica 30"

CONES = ["04", "4", "10"]
LIMITS_SOURCE = {
    "04": "cone_04",
    "4": "midpoint:cone_3+cone_5",  # the Science Lab ruling for a cone with no row
    "10": "cone_10",
}


@pytest.fixture
def app(test_db_path):
    with patch.dict(
        "os.environ",
        {
            "DATABASE_PATH": test_db_path,
            "AI_PROVIDER": "lmstudio",
            "LM_STUDIO_URL": DEAD_AI,
            "LM_STUDIO_MODEL": "test-model",
        },
    ):
        from server import create_app

        return create_app({"mode": "personal", "database": {"path": test_db_path}})


@pytest.fixture
def client(app):
    # The rate limiter is a process-global bucket per client address shared
    # with every other test file; these tests get their own address.
    with patch.dict("os.environ", {"TRUSTED_PROXY": "127.0.0.1"}):
        test_client = app.test_client()
        test_client.environ_base["HTTP_X_FORWARDED_FOR"] = "10.42.0.141"
        yield test_client


def _cli_surface(cone: str) -> str:
    """What the command line says about BASE_RECIPE at `cone`."""
    run = subprocess.run(
        [
            sys.executable,
            "-m",
            "openglaze_cli",
            "umf",
            "--recipe",
            BASE_RECIPE,
            "--cone",
            cone,
        ],
        cwd=ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    assert run.returncode == 0, run.stderr
    return json.loads(run.stdout)["surface_prediction"]


def _create_glaze(client, name, recipe, **fields):
    resp = client.post(
        "/api/glazes",
        data=json.dumps(
            {
                "name": name,
                "family": "Test",
                "hex": "#000000",
                "recipe": recipe,
                **fields,
            }
        ),
        content_type="application/json",
    )
    assert resp.status_code == 201, resp.data
    return json.loads(resp.data)["id"]


def test_glaze_record_carries_its_cone_to_the_browser(client):
    # Measured on master 0bb1d8c7: a glaze posted with cone "04" was stored and
    # returned without any cone, so the combination panel could never send one
    # and judged every glaze by the flat thresholds.
    glaze_id = _create_glaze(client, "Cone Carrier 04", BASE_RECIPE, cone="04")

    assert client.get(f"/api/glazes/{glaze_id}").get_json()["cone"] == "04"
    listed = {g["id"]: g for g in client.get("/api/glazes").get_json()}
    assert listed[glaze_id]["cone"] == "04"


def test_glaze_record_without_a_cone_has_nothing_to_send(client):
    glaze_id = _create_glaze(client, "Cone Carrier none", BASE_RECIPE)

    record = client.get(f"/api/glazes/{glaze_id}").get_json()
    assert not (record.get("cone") or "").strip()


@pytest.mark.parametrize("cone", CONES)
def test_glaze_umf_route_matches_the_command_line(client, cone):
    glaze_id = _create_glaze(client, f"Cone Reader {cone}", BASE_RECIPE)

    resp = client.get(f"/api/glazes/{glaze_id}/umf?cone={cone}")

    assert resp.status_code == 200, resp.data
    body = resp.get_json()
    assert body["success"] is True
    assert body["surface_prediction"] == _cli_surface(cone)
    assert body["cone"] == cone
    assert body["limits_source"] == LIMITS_SOURCE[cone]


@pytest.mark.parametrize("cone", CONES)
def test_combination_route_matches_the_command_line(client, cone):
    _create_glaze(client, f"Cone Reader base {cone}", BASE_RECIPE)
    _create_glaze(client, f"Cone Reader top {cone}", TOP_RECIPE)
    combo = client.post(
        "/api/combinations",
        data=json.dumps(
            {"base": f"Cone Reader base {cone}", "top": f"Cone Reader top {cone}"}
        ),
        content_type="application/json",
    )
    assert combo.status_code == 201, combo.data
    combo_id = json.loads(combo.data)["id"]

    resp = client.get(f"/api/combinations/{combo_id}/compatibility?cone={cone}")

    assert resp.status_code == 200, resp.data
    body = resp.get_json()
    assert body["base_umf"]["surface_prediction"] == _cli_surface(cone)
    assert body["cone"] == cone
    assert body["base_umf"]["cone"] == cone
    assert body["base_umf"]["limits_source"] == LIMITS_SOURCE[cone]


def test_blank_cone_means_none_on_both_routes(client):
    glaze_id = _create_glaze(client, "Cone Reader blank", BASE_RECIPE)
    top_id = _create_glaze(client, "Cone Reader blank top", TOP_RECIPE)
    combo = client.post(
        "/api/combinations",
        data=json.dumps({"base": "Cone Reader blank", "top": "Cone Reader blank top"}),
        content_type="application/json",
    )
    combo_id = json.loads(combo.data)["id"]

    for path in (
        f"/api/glazes/{glaze_id}/umf?cone=",
        f"/api/glazes/{glaze_id}/umf?cone=%20",
    ):
        assert client.get(path).get_json()["cone"] == 10
    for path in (
        f"/api/combinations/{combo_id}/compatibility?cone=",
        f"/api/combinations/{combo_id}/compatibility?cone=%20",
    ):
        assert client.get(path).get_json()["cone"] == 10
    assert top_id  # the top glaze exists for the combination


def test_chemistry_routes_accept_a_zero_padded_cone(client):
    # int("04") is 4, so these routes read cone 04 as the mid-fire cone 4
    # before the one reader (and raised on spellings like "Cone 04").
    resp = client.post(
        "/api/chemistry/compare",
        data=json.dumps(
            {"recipe_a": BASE_RECIPE, "recipe_b": TOP_RECIPE, "cone": "04"}
        ),
        content_type="application/json",
    )
    assert resp.status_code == 200, resp.data
    base_umf = resp.get_json()["base_umf"]
    assert base_umf["cone"] == "04"
    assert base_umf["limits_source"] == "cone_04"
    assert base_umf["surface_prediction"] == "glossy"

    resp = client.post(
        "/api/chemistry/defects",
        data=json.dumps({"recipe": HIGH_CALCIUM, "cone": "04"}),
        content_type="application/json",
    )
    assert resp.status_code == 200, resp.data
    assert [d["defect"] for d in resp.get_json()["defects"]] == ["crazing", "pinholing"]


def test_batch_route_accepts_a_zero_padded_cone(client):
    _create_glaze(client, "Cone Reader batch", BASE_RECIPE)
    resp = client.post(
        "/api/chemistry/batch",
        data=json.dumps({"cone": "04"}),
        content_type="application/json",
    )
    assert resp.status_code == 200, resp.data
    entry = resp.get_json()["glazes"]["Cone Reader batch"]
    assert entry["cone"] == "04"
    assert entry["limits_source"] == "cone_04"
    assert entry["surface_prediction"] == "glossy"
