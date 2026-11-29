"""Every ramp in the firing tables rises with cone order, and °C agrees with °F.

Measured on master 0bb1d8c7: `firing.json` gave cone 10 a slow ramp of
1249 °C (2284 °F) under cone 9's 1257 °C (2295 °F), so the hotter cone read
cooler. The Celsius figure did not match its own Fahrenheit one either
(1249 °C is 2280 °F). The other fifteen rows are the Large Cone figures of
the Orton chart; cone 10's row alone had been taken from the Self-Supporting
cone columns.

Chart: Orton Ceramic, "Pyrometric Cones — Temperature Equivalents", page 1
in °F and page 2 in °C, Large Cones (Regular - LRB), the 108 °F/hr (60 °C/hr)
and 270 °F/hr (150 °C/hr) columns.
"""

import json
from pathlib import Path

import pytest

from core.chemistry.cones import parse_cone, sort_index

DATA = Path(__file__).resolve().parents[1] / "ceramics-foundation" / "data"

# cone: (slow °C, fast °C, slow °F, fast °F) in the Large Cone columns.
ORTON_LARGE_CONES = {
    "06": (995, 1011, 1823, 1852),
    "05": (1030, 1046, 1886, 1915),
    "04": (1060, 1070, 1940, 1958),
    "03": (1086, 1101, 1987, 2014),
    "02": (1101, 1120, 2014, 2048),
    "01": (1117, 1137, 2043, 2079),
    "1": (1136, 1154, 2077, 2109),
    "2": (1142, 1162, 2088, 2124),
    "3": (1152, 1168, 2106, 2134),
    "4": (1160, 1181, 2120, 2158),
    "5": (1184, 1205, 2163, 2201),
    "6": (1220, 1241, 2228, 2266),
    "7": (1237, 1255, 2259, 2291),
    "8": (1247, 1269, 2277, 2316),
    "9": (1257, 1278, 2295, 2332),
    "10": (1282, 1303, 2340, 2377),
}

RAMPS = ("slow_ramp_c", "fast_ramp_c", "slow_ramp_f", "fast_ramp_f")


def _firing() -> dict:
    return json.loads((DATA / "firing.json").read_text())["cones"]


def _schedules() -> dict:
    cones = json.loads((DATA / "firing-schedules.json").read_text())[
        "cone_temperatures"
    ]
    return {k: v for k, v in cones.items() if isinstance(v, dict)}


def _in_orton_order(rows: dict) -> list[str]:
    """Cone keys coolest to hottest: 06, 05, …, 01, 1, 2, …, 10."""
    cones = [parse_cone(key) for key in rows]
    assert None not in cones, "every key is a cone the one cone reader knows"
    return [key for _, key in sorted(zip(map(sort_index, cones), rows))]


@pytest.mark.parametrize("field", RAMPS)
def test_every_ramp_in_firing_json_rises_with_cone_order(field):
    rows = _firing()
    order = _in_orton_order(rows)

    for cooler, hotter in zip(order, order[1:]):
        assert rows[hotter][field] > rows[cooler][field], (
            f"cone {hotter} reads cooler than cone {cooler} on {field}: "
            f"{rows[hotter][field]} is not above {rows[cooler][field]}"
        )


@pytest.mark.parametrize("field", ("slow_c", "fast_c"))
def test_every_ramp_in_firing_schedules_rises_with_cone_order(field):
    rows = _schedules()
    order = _in_orton_order(rows)

    for cooler, hotter in zip(order, order[1:]):
        assert rows[hotter][field] > rows[cooler][field], (
            f"cone {hotter} reads cooler than cone {cooler} on {field}: "
            f"{rows[hotter][field]} is not above {rows[cooler][field]}"
        )


def test_cone_10_is_not_below_cone_9_in_either_unit():
    row = _firing()

    assert row["10"]["slow_ramp_c"] > row["9"]["slow_ramp_c"]
    assert row["10"]["slow_ramp_f"] > row["9"]["slow_ramp_f"]
    assert row["10"]["fast_ramp_c"] > row["9"]["fast_ramp_c"]
    assert row["10"]["fast_ramp_f"] > row["9"]["fast_ramp_f"]


@pytest.mark.parametrize("cone", list(ORTON_LARGE_CONES))
def test_firing_json_row_is_the_charts_large_cone_row(cone):
    row = _firing()[cone]

    assert tuple(row[field] for field in RAMPS) == ORTON_LARGE_CONES[cone]


def test_firing_schedules_cone_temperatures_are_the_charts_large_cone_rows():
    rows = _schedules()

    for cone, row in rows.items():
        assert (row["slow_c"], row["fast_c"]) == ORTON_LARGE_CONES[cone][:2]


@pytest.mark.parametrize("ramp", ("slow", "fast"))
def test_fahrenheit_agrees_with_celsius(ramp):
    for cone, row in _firing().items():
        celsius, fahrenheit = row[f"{ramp}_ramp_c"], row[f"{ramp}_ramp_f"]

        assert abs(round(celsius * 9 / 5 + 32) - fahrenheit) <= 1, (
            f"cone {cone} {ramp} ramp: {celsius} °C is {round(celsius * 9 / 5 + 32)} °F, "
            f"not {fahrenheit} °F"
        )


def test_the_fast_ramp_is_hotter_than_the_slow_ramp():
    for cone, row in _firing().items():
        assert row["fast_ramp_c"] > row["slow_ramp_c"], cone
        assert row["fast_ramp_f"] > row["slow_ramp_f"], cone
