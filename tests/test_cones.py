"""One cone reader: parsing, keys, buckets, Orton order, limits stand-ins, confidence.

Every surface reads a cone through `core.chemistry.cones`, so these tables pin
what one spelling means everywhere. The limits table is the Science Lab ruling
of 2026-11-29 (card t_e4c91a79, comment 15582): own row, else the per-oxide
midpoint of the bracketing rows in Orton order, else the end row; half cones
interpolate; 05½ parses; the clamp notice has a second text for 07 and cooler.
"""

import json

import pytest

from core.chemistry import defects as defects_module
from core.chemistry import umf
from core.chemistry.cones import (
    DEFAULT_LIMITS,
    cone_bucket,
    cone_key,
    parse_cone,
    resolve_limits,
    sort_index,
)
from core.chemistry.data_loader import load_umf_targets
from core.chemistry.defects import predict_defects
from core.chemistry.optimizer import RecipeOptimizer
from core.chemistry.umf import (
    _cone_key_candidates,
    _cone_threshold_number,
    _get_surface_thresholds,
    calculate_umf,
    get_limit_formulas,
    limit_deviations,
)

# SiO2:Al2O3 4.04: glossy at cone 04 (low-fire line 4.0), satin at cone 6 and 10.
NEPHELINE = "Nepheline Syenite 40, Silica 10, Whiting 20, Kaolin 30"
# KNaO about 1.00: far outside every row's 0.1-0.5.
FAR_OUTSIDE = NEPHELINE
# Worst oxide 5 % over its cone-10 range.
NEAR_EDGE = "Custer Feldspar 45, Silica 25, Whiting 18, EPK 12"
# Every oxide inside its cone-10 range.
INSIDE = "Whiting 40, Nepheline Syenite 30, Silica 30"
HIGH_CALCIUM = "Whiting 40, Nepheline Syenite 30, Silica 30"


class TestParseCone:
    @pytest.mark.parametrize(
        "value, series, number, half, text",
        [
            (6, "regular", 6, False, "6"),
            (1, "regular", 1, False, "1"),
            (10, "regular", 10, False, "10"),
            (42, "regular", 42, False, "42"),
            (6.0, "regular", 6, False, "6"),
            (5.5, "regular", 5, True, "5.5"),
            (12.5, "regular", 12, True, "12.5"),
            ("6", "regular", 6, False, "6"),
            (" 6 ", "regular", 6, False, "6"),
            ("Cone 6", "regular", 6, False, "6"),
            ("CONE-10", "regular", 10, False, "10"),
            ("cone_04", "zero", 4, False, "04"),
            ("#4", "regular", 4, False, "4"),
            ("5½", "regular", 5, True, "5.5"),
            ("Cone 5½", "regular", 5, True, "5.5"),
            ("5 1/2", "regular", 5, True, "5.5"),
            ("12½", "regular", 12, True, "12.5"),
            ("06", "zero", 6, False, "06"),
            ("04", "zero", 4, False, "04"),
            ("01", "zero", 1, False, "01"),
            ("013", "zero", 13, False, "013"),
            ("022", "zero", 22, False, "022"),
            ("Cone 04", "zero", 4, False, "04"),
            ("05½", "zero", 5, True, "05.5"),
            ("05.5", "zero", 5, True, "05.5"),
            ("05 1/2", "zero", 5, True, "05.5"),
        ],
    )
    def test_accepted(self, value, series, number, half, text):
        cone = parse_cone(value)
        assert cone is not None, value
        assert (cone.series, cone.number, cone.half, cone.text) == (
            series,
            number,
            half,
            text,
        )

    @pytest.mark.parametrize(
        "value",
        [
            "0",
            0,
            "6a",
            "",
            None,
            "5-6",
            "abc",
            -6,
            "-6",
            "43",
            43,
            "023",
            0.5,
            5.25,
            "5.55",
            "½",
            "cone",
            "Cone 0",
            "00",
            "Cone 43",
            True,
            [],
            0.0,
            float("nan"),
            "6.0",  # a string spelled like a float is not one of the spellings
            "0 4",
        ],
    )
    def test_rejected(self, value):
        assert parse_cone(value) is None, value

    def test_six_and_zero_six_are_different_cones(self):
        assert parse_cone("6").text == "6"
        assert parse_cone("06").text == "06"
        assert cone_key(parse_cone("6")) == "cone_6"
        assert cone_key(parse_cone("06")) == "cone_06"


class TestConeKeyAndBucket:
    @pytest.mark.parametrize(
        "spelling, key",
        [
            ("04", "cone_04"),
            ("022", "cone_022"),
            ("01", "cone_01"),
            ("6", "cone_6"),
            ("Cone 6", "cone_6"),
            ("5.5", "cone_5.5"),
            ("5½", "cone_5.5"),
            ("05½", "cone_05.5"),
        ],
    )
    def test_key(self, spelling, key):
        assert cone_key(parse_cone(spelling)) == key

    @pytest.mark.parametrize(
        "value, bucket",
        [
            (None, "high_fire"),
            ("", "high_fire"),
            ("abc", "high_fire"),
            ("04", "low_fire"),
            ("06", "low_fire"),
            ("022", "low_fire"),
            ("05½", "low_fire"),
            (1, "low_fire"),
            (3, "low_fire"),
            ("3", "low_fire"),
            (4, "mid_range"),
            ("4", "mid_range"),
            (5.5, "mid_range"),
            (6, "mid_range"),
            ("6", "mid_range"),
            (7, "high_fire"),
            (10, "high_fire"),
            (42, "high_fire"),
        ],
    )
    def test_bucket(self, value, bucket):
        assert cone_bucket(parse_cone(value)) == bucket


class TestOrtonOrder:
    def test_cool_to_hot(self):
        spelled = ["10", "6", "1", "04", "06", "022", "5.5", "05½", "01", "05", "12½"]
        ordered = sorted(spelled, key=lambda s: sort_index(parse_cone(s)))
        assert ordered == [
            "022",
            "06",
            "05½",
            "05",
            "04",
            "01",
            "1",
            "5.5",
            "6",
            "10",
            "12½",
        ]

    def test_zero_series_sorts_below_every_regular_cone(self):
        assert sort_index(parse_cone("01")) < sort_index(parse_cone("1"))
        assert sort_index(parse_cone("06")) < sort_index(parse_cone("6"))
        assert sort_index(parse_cone("022")) < sort_index(parse_cone("06"))


def _plain(cone, end):
    return (
        f"Cone {cone} has no limits row of its own; judged against the cone "
        f"{end} row, the closest cone in the table."
    )


def _rough(cone, end):
    return (
        f"Cone {cone} has no limits row of its own; the table has none that "
        f"cool, so it is judged against its coolest row, cone {end}. Treat "
        f"the limits result as a rough guide."
    )


def _midpoint(cone, cooler, hotter):
    return (
        f"Cone {cone} has no limits row of its own; judged against the midpoint "
        f"of the cone {cooler} and cone {hotter} rows."
    )


# Every Orton cone from 022 to 13 (plus the halves the ruling names and the
# first cone past the clamp), with the row it is judged by and its notice.
# Sources and values copied from the Science Lab's table (comment 15582).
ORTON_TABLE = [
    ("022", "clamp:cone_04", _rough("022", "04")),
    ("021", "clamp:cone_04", _rough("021", "04")),
    ("020", "clamp:cone_04", _rough("020", "04")),
    ("019", "clamp:cone_04", _rough("019", "04")),
    ("018", "clamp:cone_04", _rough("018", "04")),
    ("017", "clamp:cone_04", _rough("017", "04")),
    ("016", "clamp:cone_04", _rough("016", "04")),
    ("015", "clamp:cone_04", _rough("015", "04")),
    ("014", "clamp:cone_04", _rough("014", "04")),
    ("013", "clamp:cone_04", _rough("013", "04")),
    ("012", "clamp:cone_04", _rough("012", "04")),
    ("011", "clamp:cone_04", _rough("011", "04")),
    ("010", "clamp:cone_04", _rough("010", "04")),
    ("09", "clamp:cone_04", _rough("09", "04")),
    ("08", "clamp:cone_04", _rough("08", "04")),
    ("07", "clamp:cone_04", _rough("07", "04")),
    ("06", "clamp:cone_04", _plain("06", "04")),
    ("05½", "clamp:cone_04", _plain("05.5", "04")),
    ("05", "clamp:cone_04", _plain("05", "04")),
    ("04", "cone_04", None),
    ("03", "midpoint:cone_04+cone_02", _midpoint("03", "04", "02")),
    ("02", "cone_02", None),
    ("01", "midpoint:cone_02+cone_1", _midpoint("01", "02", "1")),
    ("1", "cone_1", None),
    ("2", "cone_2", None),
    ("3", "cone_3", None),
    ("4", "midpoint:cone_3+cone_5", _midpoint("4", "3", "5")),
    ("5", "cone_5", None),
    ("5½", "midpoint:cone_5+cone_6", _midpoint("5.5", "5", "6")),
    ("6", "cone_6", None),
    ("7", "cone_7", None),
    ("8", "cone_8", None),
    ("9", "cone_9", None),
    ("10", "cone_10", None),
    ("11", "cone_11", None),
    ("12", "clamp:cone_11", _plain("12", "11")),
    ("12½", "clamp:cone_11", _plain("12.5", "11")),
    ("13", "clamp:cone_11", _plain("13", "11")),
    ("13½", "clamp:cone_11", _plain("13.5", "11")),
    ("16", "clamp:cone_11", _plain("16", "11")),
]


@pytest.fixture(scope="module")
def ranges():
    rows = umf._limit_rows(load_umf_targets())
    assert rows, "the limits table (umf-target-ranges.json) did not load"
    return rows


class TestResolveLimits:
    @pytest.mark.parametrize("spelling, source, note", ORTON_TABLE)
    def test_table(self, ranges, spelling, source, note):
        resolution = resolve_limits(parse_cone(spelling), ranges)
        assert resolution.source == source
        assert resolution.note == note

    @pytest.mark.parametrize(
        "spelling, al2o3, sio2, b2o3",
        [
            ("022", (0.15, 0.4), (2.0, 4.0), (0.0, 0.5)),
            ("06", (0.15, 0.4), (2.0, 4.0), (0.0, 0.5)),
            ("05½", (0.15, 0.4), (2.0, 4.0), (0.0, 0.5)),
            ("04", (0.15, 0.4), (2.0, 4.0), (0.0, 0.5)),
            ("03", (0.165, 0.425), (2.0, 4.25), (0.0, 0.475)),
            ("02", (0.18, 0.45), (2.0, 4.5), (0.0, 0.45)),
            ("01", (0.19, 0.45), (2.0, 4.5), (0.0, 0.45)),
            ("1", (0.2, 0.45), (2.0, 4.5), (0.0, 0.45)),
            ("3", (0.22, 0.48), (2.3, 4.7), (0.0, 0.42)),
            ("4", (0.23, 0.485), (2.35, 4.75), (0.0, 0.41)),
            ("5", (0.24, 0.49), (2.4, 4.8), (0.0, 0.4)),
            ("5½", (0.245, 0.495), (2.45, 4.9), (0.0, 0.4)),
            ("6", (0.25, 0.5), (2.5, 5.0), (0.0, 0.4)),
            ("10", (0.2, 0.6), (2.5, 6.0), (0.0, 0.3)),
            ("12", (0.2, 0.6), (2.5, 6.0), (0.0, 0.3)),
        ],
    )
    def test_values(self, ranges, spelling, al2o3, sio2, b2o3):
        formulas = resolve_limits(parse_cone(spelling), ranges).formulas
        assert (formulas["Al2O3"], formulas["SiO2"], formulas["B2O3"]) == (
            al2o3,
            sio2,
            b2o3,
        )

    def test_midpoint_is_the_mean_of_lows_and_highs(self, ranges):
        # Cone 4 has no row: mean of the cone 3 and cone 5 rows, every oxide.
        formulas = resolve_limits(parse_cone("4"), ranges).formulas
        for oxide, (lo, hi) in formulas.items():
            lo3, hi3 = ranges["cone_3"][oxide]
            lo5, hi5 = ranges["cone_5"][oxide]
            assert (lo, hi) == (round((lo3 + lo5) / 2, 4), round((hi3 + hi5) / 2, 4))

    def test_no_cone_gives_the_builtin_cone_10_ranges(self, ranges):
        resolution = resolve_limits(None, ranges)
        assert resolution.source == "default:cone_10"
        assert resolution.note is None
        assert resolution.formulas == DEFAULT_LIMITS

    def test_no_table_gives_the_builtin_cone_10_ranges(self):
        for empty in ({}, None):
            resolution = resolve_limits(parse_cone("06"), empty)
            assert resolution.source == "default:cone_10"
            assert resolution.note is None
            assert resolution.formulas == DEFAULT_LIMITS


class TestLimitsThroughUmf:
    def test_get_limit_formulas_never_reads_a_regular_row_for_the_zero_series(self):
        assert get_limit_formulas("06")["Al2O3"] == (0.15, 0.4)
        assert get_limit_formulas(6)["Al2O3"] == (0.25, 0.5)
        assert get_limit_formulas("04") != get_limit_formulas(4)
        assert get_limit_formulas("4")["Al2O3"] == (0.23, 0.485)

    def test_a_cone_without_a_row_is_no_longer_the_cone_10_default(self):
        assert get_limit_formulas(4) != get_limit_formulas(10)
        assert get_limit_formulas("06") != get_limit_formulas(10)

    def test_not_a_cone_gives_the_defaults(self):
        assert get_limit_formulas("abc") == DEFAULT_LIMITS
        assert get_limit_formulas("0") == DEFAULT_LIMITS

    def test_no_table_gives_the_defaults(self, ranges, monkeypatch):
        monkeypatch.setattr(umf, "load_umf_targets", lambda: None)
        assert get_limit_formulas(6) == DEFAULT_LIMITS
        assert umf._LIMIT_FORMULAS_DEFAULT == DEFAULT_LIMITS

    def test_lean_wrappers_stay_importable(self):
        assert _cone_key_candidates("06") == ["cone_06"]
        assert _cone_key_candidates("4") == ["cone_4"]
        assert _cone_key_candidates("abc") == []
        assert _cone_key_candidates(None) == []

    @pytest.mark.parametrize(
        "cone, number",
        [
            ("0", 10),  # was 0: cone 0 does not exist
            (0, 10),
            (6.0, 6),  # was 10
            ("04", 0),
            ("06", 0),
            ("022", 0),
            (4, 4),
            (6, 6),
            (7, 7),
            ("6a", 10),
            (None, 10),
        ],
    )
    def test_threshold_number_deltas(self, cone, number):
        assert _cone_threshold_number(cone) == number

    def test_thresholds_follow_the_bucket(self):
        assert _get_surface_thresholds("05½") == (4.0, 3.0)
        assert _get_surface_thresholds(5.5) == (4.5, 3.5)
        assert _get_surface_thresholds("6.0") == (5.0, 4.0)  # not a cone: cone 10

    def test_calculate_names_the_row_and_reads_low_fire(self):
        low = calculate_umf(NEPHELINE, cone="06")
        assert low.limits_source == "clamp:cone_04"
        assert low.cone_note == _plain("06", "04")
        assert low.surface_prediction == "glossy"

        mid = calculate_umf(NEPHELINE, cone=6)
        assert mid.limits_source == "cone_6"
        assert mid.cone_note is None
        assert mid.surface_prediction == "satin"

        middle = calculate_umf(NEPHELINE, cone=4)
        assert middle.limits_source == "midpoint:cone_3+cone_5"
        assert middle.cone_note == _midpoint("4", "3", "5")

    @pytest.mark.parametrize(
        "cone, echoed",
        [("04", "04"), (4, 4), ("Cone 04", "Cone 04"), (6.0, 6.0), (None, 10)],
    )
    def test_cone_echoes_the_caller(self, cone, echoed):
        assert calculate_umf(NEPHELINE, cone=cone).cone == echoed

    def test_to_dict_carries_the_new_keys(self):
        body = calculate_umf(NEPHELINE, cone="06").to_dict()
        assert body["cone_note"] == _plain("06", "04")
        assert body["limits_source"] == "clamp:cone_04"
        assert json.loads(json.dumps(body))["cone_note"].startswith("Cone 06")

    @pytest.mark.parametrize("cone", ["abc", 0, "0", "6a", "5-6"])
    def test_not_a_cone_warns_and_reads_as_cone_10(self, cone):
        result = calculate_umf(NEPHELINE, cone=cone)
        assert result.warnings == [f"{cone} is not a cone number; analysed as cone 10."]
        assert result.limits_source == "default:cone_10"
        assert result.cone_note is None
        assert (
            result.surface_prediction
            == calculate_umf(NEPHELINE, cone=10).surface_prediction
        )
        assert result.limit_warnings == calculate_umf(NEPHELINE, cone=10).limit_warnings

    def test_a_cone_adds_no_warning(self):
        assert calculate_umf(NEPHELINE, cone="Cone 04").warnings == []
        assert calculate_umf(NEPHELINE, cone=6.0).warnings == []

    def test_defects_accept_the_zero_series_spelling(self):
        low = predict_defects(HIGH_CALCIUM, cone="04")
        assert [d.defect for d in low.defects] == ["crazing", "pinholing"]
        assert [d.defect for d in predict_defects(HIGH_CALCIUM, cone="06").defects] == [
            "crazing",
            "pinholing",
        ]
        assert [d.defect for d in predict_defects(HIGH_CALCIUM, cone=10).defects] == [
            "crazing"
        ]

    def test_optimizer_evaluator_reads_a_text_cone(self):
        stiff = calculate_umf(
            "Custer Feldspar 30, Silica 5, Whiting 25, EPK 40", cone="04"
        )
        for target in ("more_matte", "more_glossy"):
            score = RecipeOptimizer._surface_evaluator(target, stiff)(stiff)
            assert score == (0.0, 999.0)

    def test_defect_rules_compare_cone_numbers_not_text(self):
        # sio2_al2o3 under 4 at cone 10 (stiff); the same recipe at cone 04 is not.
        stiff = "Custer Feldspar 30, Silica 5, Whiting 25, EPK 40"
        names_10 = [d.defect for d in predict_defects(stiff, cone=10).defects]
        names_04 = [d.defect for d in predict_defects(stiff, cone="04").defects]
        names_06 = [d.defect for d in predict_defects(stiff, cone="06").defects]
        assert any("stiff" in n or "matte" in n for n in names_10)
        assert not any("stiff" in n or "matte" in n for n in names_04)
        assert names_04 == names_06  # "04" and "06" are both the zero series
        assert defects_module.DefectPredictor()._pinholing_and_color_risks(
            {"CaO": 0.75}, "04", 0
        )


class TestConfidenceLimits:
    def test_far_outside_says_low(self):
        result = calculate_umf(FAR_OUTSIDE, cone=10)
        assert result.confidence["limits"] == "low"
        assert result.confidence["overall"] == "low"

    def test_near_the_edge_says_medium(self):
        assert calculate_umf(NEAR_EDGE, cone=10).confidence["limits"] == "medium"

    def test_inside_says_high(self):
        assert calculate_umf(INSIDE, cone=10).confidence["limits"] == "high"

    @pytest.mark.parametrize(
        "knao, expected",
        [
            (0.0, []),  # the zero-oxide rule: an oxide at exactly 0 raises nothing
            (0.4, []),
            (0.09 / 2 + 0.09 / 2, [pytest.approx(0.1)]),  # below the low end
            (0.58, [pytest.approx(0.16)]),
        ],
    )
    def test_limit_deviations_use_the_check_limits_conditions(self, knao, expected):
        limits = {"KNaO": (0.1, 0.5), "CaO": (0.2, 0.8)}
        umf_formula = {"K2O": knao / 2, "Na2O": knao / 2, "CaO": 0.5}
        assert limit_deviations(umf_formula, limits) == expected

    def test_limit_deviations_follow_each_warning(self):
        limits = {"KNaO": (0.1, 0.5), "CaO": (0.2, 0.8), "MgO": (0.0, 0.4)}
        umf_formula = {"K2O": 0.2, "Na2O": 0.1, "CaO": 0.95, "MgO": 0.0}
        # CaO 15 % of the way over its high end; MgO at 0 is not below.
        assert limit_deviations(umf_formula, limits) == [pytest.approx(0.15 / 0.8)]
        analyzer = umf.UMFAnalyzer()
        assert len(analyzer._check_limits(umf_formula, 10, limits)) == 1

    @pytest.mark.parametrize(
        "deviations, expected",
        [
            ([], "high"),
            ([0.01], "medium"),
            ([0.2], "medium"),
            ([0.21], "low"),
            ([0.0, 1.5], "low"),
        ],
    )
    def test_thresholds(self, deviations, expected):
        confidence = umf.UMFAnalyzer()._build_confidence(deviations, "high")
        assert confidence["limits"] == expected
        assert confidence["overall"] == expected


class TestCombinedAlkaliBoundary:
    """K2O + Na2O is compared as a four-decimal value, not as a float sum.

    Measured on master 5e327ec3 (Product, card t_be97980c comment 15597):
    0.01 + 0.09 summed to 0.09999999999999999 and flagged "below" the 0.1
    lower limit; about one in five four-decimal splits of 0.10 did.
    """

    LIMITS = {"KNaO": (0.1, 0.5)}  # every row's combined-alkali range

    @pytest.mark.parametrize(
        "k2o, na2o", [(0.01, 0.09), (0.09, 0.01), (0.0003, 0.0997)]
    )
    def test_a_split_that_adds_to_the_limit_is_not_below(self, k2o, na2o):
        formula = {"K2O": k2o, "Na2O": na2o}
        assert umf.UMFAnalyzer()._check_limits(formula, 6, self.LIMITS) == []
        assert limit_deviations(formula, self.LIMITS) == []

    def test_a_split_that_adds_to_the_upper_limit_is_not_above(self):
        formula = {"K2O": 0.25, "Na2O": 0.25}
        assert umf.UMFAnalyzer()._check_limits(formula, 6, self.LIMITS) == []
        assert limit_deviations(formula, self.LIMITS) == []

    def test_just_below_still_flags(self):
        formula = {"K2O": 0.0099, "Na2O": 0.09}
        warnings = umf.UMFAnalyzer()._check_limits(formula, 6, self.LIMITS)
        assert len(warnings) == 1 and "KNaO (0.10) is below" in warnings[0]
        assert limit_deviations(formula, self.LIMITS) == [pytest.approx(0.001)]

    def test_just_above_still_flags(self):
        formula = {"K2O": 0.01, "Na2O": 0.495}
        warnings = umf.UMFAnalyzer()._check_limits(formula, 6, self.LIMITS)
        assert len(warnings) == 1 and "KNaO (0.51) is above" in warnings[0]
        assert limit_deviations(formula, self.LIMITS) == [pytest.approx(0.01)]

    def test_confidence_reads_a_range_through_a_recipe(self):
        # The evidence file's "flux bomb" (section 6): KNaO 1.00 against
        # 0.1-0.5 said "medium" on master because the prose parse failed.
        # Far outside on every row: the limits verdict comes from the numbers.
        flux_bomb = "Nepheline Syenite 70, Kaolin 30"
        for cone in ("6", "04", 10):
            result = calculate_umf(flux_bomb, cone=cone)
            assert result.confidence["limits"] == "low"
            assert any(w.startswith("KNaO") for w in result.limit_warnings)
        assert calculate_umf(INSIDE, cone=10).confidence["limits"] == "high"
        assert calculate_umf(NEAR_EDGE, cone=10).confidence["limits"] == "medium"
