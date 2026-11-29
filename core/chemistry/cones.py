"""One reader for firing cones.

Every surface (limits, surface thresholds, web routes, CLI, MCP) reads a cone
through this module, so one spelling means one cone everywhere:

- the zero series (01 to 022) is low fire and never reads a regular row;
- a cone without its own limits row is judged against the per-oxide midpoint
  of the rows bracketing it in Orton order, or against the table's end row,
  and the result names the row it used.

The stand-in rule (Science Lab ruling, 2026-11-29): own row, else the per-oxide
midpoint of the nearest rows cooler and hotter in Orton order, else the end row
(cone 04 below 04, cone 11 above 11). A half cone takes the midpoint of the
rows its two whole neighbours resolve to; when both clamp to one row, it takes
that row.
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from typing import Any, Dict, Optional, Tuple

Range = Tuple[float, float]  # (lo, hi)
Row = Dict[str, Range]  # oxide -> (lo, hi)
Table = Dict[str, Row]  # limits-table key ("cone_6") -> row

ZERO = "zero"
REGULAR = "regular"
ZERO_MAX = 22  # cone 022 is the coolest Orton cone
REGULAR_MAX = 42  # cone 42 is the hottest Orton cone

# Cone 10 ranges, used when there is no cone or no table. Targets, not limits:
# many good glazes sit outside them.
DEFAULT_LIMITS: Row = {
    "K2O": (0.0, 0.5),
    "Na2O": (0.0, 0.5),
    "KNaO": (0.1, 0.5),  # combined
    "CaO": (0.2, 0.8),
    "MgO": (0.0, 0.4),
    "BaO": (0.0, 0.3),
    "ZnO": (0.0, 0.3),
    "Al2O3": (0.2, 0.6),
    "SiO2": (2.5, 6.0),
    "B2O3": (0.0, 0.3),
}

# "04" / "022" (zero series) or "6" / "42" (regular), then an optional half:
# "5.5", "5½", "5 1/2".
_SPELLING = re.compile(r"^(?P<stem>0[0-9]{1,2}|[0-9]{1,2})(?P<half>\.5|½| 1/2)?$")


@dataclass(frozen=True)
class Cone:
    """A firing cone.

    `series` is "zero" (04, 06) or "regular" (6, 10); `number` is the whole
    part, so cone 5½ has number 5 and half=True. `text` is the canonical
    spelling ("04", "6", "5.5") and is derived from the other three.
    """

    series: str
    number: int
    half: bool = False
    text: str = field(init=False)

    def __post_init__(self) -> None:
        stem = f"0{self.number}" if self.series == ZERO else str(self.number)
        spelled = f"{stem}.5" if self.half else stem
        object.__setattr__(self, "text", spelled)


@dataclass(frozen=True)
class LimitsResolution:
    """The limits row a cone is judged against, and where it came from.

    `formulas` maps oxide to (lo, hi). `source` names the row: "cone_6" for a
    row of its own, "midpoint:cone_3+cone_5", "clamp:cone_04" or
    "default:cone_10". `note` is the sentence to show a potter when the row is
    a stand-in, else None.
    """

    formulas: Row
    source: str
    note: Optional[str] = None

    def range_parts(self, cone: Any) -> Tuple[str, str]:
        """How a limits sentence names this row when it judges `cone`.

        Returns (the range, the tail). A row of the cone's own, and the
        built-in cone 10 row, read "the typical cone 6 range" with no tail. A
        stand-in names the row it copies and the cone it stands in for:
        ("the cone 04 range", ", used for cone 05"), or
        ("the midpoint of the cone 3 and cone 5 ranges", ", used for cone 4").
        """
        for prefix in ("midpoint:", "clamp:"):
            if self.source.startswith(prefix):
                rows = self.source[len(prefix) :].split("+")
                named = " and ".join(
                    f"cone {key.removeprefix('cone_')}" for key in rows
                )
                the_range = (
                    f"the midpoint of the {named} ranges"
                    if prefix == "midpoint:"
                    else f"the {named} range"
                )
                return the_range, f", used for cone {cone}"
        return f"the typical cone {cone} range", ""


def _cone(series: str, number: int, half: bool = False) -> Optional[Cone]:
    """A cone of `series`, or None when the series has no such cone."""
    top = ZERO_MAX if series == ZERO else REGULAR_MAX
    if number < 1 or number > top or (half and number == top):
        return None
    return Cone(series, number, half)


def _float_cone(value: float) -> Optional[Cone]:
    if value.is_integer():
        return _cone(REGULAR, int(value))
    if (value * 2).is_integer():  # ends in .5
        return _cone(REGULAR, int(value // 1), half=True)
    return None


def parse_cone(value: Any) -> Optional[Cone]:
    """Read a cone from whatever a caller passes; None when it is not a cone.

    Accepted: an int of 1 or more (regular series); a float that is a whole
    number (that regular cone) or ends in .5 (that regular cone plus a half).
    A string, case-insensitive, with an optional "cone" prefix and separators
    (space, `-`, `_`, `#`), then a zero-series spelling (a leading "0", two or
    three digits, 1 to 22: "06", "04", "022"), a regular number (no leading
    zero, 1 to 42), or a half ("5.5", "5½", "5 1/2"; "05½" for the zero series).
    Anything else is None: "0", "6a", "", None, "5-6", "abc", negatives.
    """
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        return _cone(REGULAR, value)
    if isinstance(value, float):
        return _float_cone(value)
    if not isinstance(value, str):
        return None
    text = value.strip().lower()
    if text.startswith("cone"):
        text = text[4:].strip(" -_#")
    elif text.startswith("-"):
        return None
    else:
        text = text.strip(" _#")
    match = _SPELLING.match(text)
    if match is None:
        return None
    stem = match["stem"]
    series = ZERO if stem.startswith("0") else REGULAR
    return _cone(series, int(stem), half=match["half"] is not None)


def cone_key(c: Cone) -> str:
    """The limits-table key: "cone_04", "cone_022", "cone_6", "cone_5.5"."""
    return f"cone_{c.text}"


def cone_bucket(c: Optional[Cone]) -> str:
    """The surface-threshold bucket: "low_fire", "mid_range" or "high_fire".

    No cone keeps meaning cone 10. The zero series is all low fire; the
    regular series is read by its whole number (3 or less low, 4 to 6 mid, 7
    or more high).
    """
    if c is None:
        return "high_fire"
    if c.series == ZERO:
        return "low_fire"
    if c.number <= 3:
        return "low_fire"
    if c.number <= 6:
        return "mid_range"
    return "high_fire"


def sort_index(c: Cone) -> float:
    """Position in the Orton order, cool to hot (smaller is cooler).

    The zero series sorts below every regular cone and inside it the larger
    number is cooler: 06 (-6) < 05½ (-5.5) < 05 (-5) < ... < 01 (-1) < 1 < 1.5.
    """
    step = c.number + (0.5 if c.half else 0.0)
    return -step if c.series == ZERO else step


def _cooler_neighbour(c: Cone) -> Optional[Cone]:
    """The whole cone next cooler than `c` in Orton order, if the series has one."""
    if c.series == ZERO:
        return _cone(ZERO, c.number + 1)
    if c.half:
        return _cone(REGULAR, c.number)
    return _cone(REGULAR, c.number - 1) or _cone(ZERO, 1)


def _hotter_neighbour(c: Cone) -> Optional[Cone]:
    """The whole cone next hotter than `c` in Orton order, if the series has one."""
    if c.series == ZERO:
        if c.half:
            return _cone(ZERO, c.number)
        return _cone(ZERO, c.number - 1) or _cone(REGULAR, 1)
    return _cone(REGULAR, c.number + 1)


def _bracket(c: Cone, ranges: Table) -> Tuple[Optional[Cone], Optional[Cone]]:
    """The nearest whole cones cooler and hotter than `c` that have a row."""
    cooler, hotter = _cooler_neighbour(c), _hotter_neighbour(c)
    while cooler is not None and cone_key(cooler) not in ranges:
        cooler = _cooler_neighbour(cooler)
    while hotter is not None and cone_key(hotter) not in ranges:
        hotter = _hotter_neighbour(hotter)
    return cooler, hotter


def _default() -> LimitsResolution:
    return LimitsResolution(dict(DEFAULT_LIMITS), "default:cone_10", None)


def _midpoint(cooler_row: Row, hotter_row: Row) -> Row:
    """Per-oxide mean of the lows and of the highs, rounded to 4 decimals."""
    merged: Row = {}
    for oxide, (lo, hi) in cooler_row.items():
        if oxide in hotter_row:
            other_lo, other_hi = hotter_row[oxide]
            merged[oxide] = (
                round((lo + other_lo) / 2, 4),
                round((hi + other_hi) / 2, 4),
            )
        else:
            merged[oxide] = (lo, hi)
    for oxide, bounds in hotter_row.items():
        merged.setdefault(oxide, bounds)
    return merged


def _midpoint_note(c: Cone, cooler: Cone, hotter: Cone) -> str:
    return (
        f"Cone {c.text} has no limits row of its own; judged against the midpoint "
        f"of the cone {cooler.text} and cone {hotter.text} rows."
    )


# A cone cooler than 06 is three or more steps from cone 04 in Orton order,
# so its notice says the limits are a rough guide; 05, 05½ and 06 sit next to
# it and get the plainer notice.
_ROUGH_GUIDE_BELOW = Cone(ZERO, 6)


def _clamp_note(c: Cone, end: Cone) -> str:
    """Why `c` is judged against the end row `end`."""
    if sort_index(end) > sort_index(c) and sort_index(c) < sort_index(
        _ROUGH_GUIDE_BELOW
    ):
        return (
            f"Cone {c.text} has no limits row of its own; the table has none that "
            f"cool, so it is judged against its coolest row, cone {end.text}. Treat "
            f"the limits result as a rough guide."
        )
    return (
        f"Cone {c.text} has no limits row of its own; judged against the cone "
        f"{end.text} row, the closest cone in the table."
    )


def _clamped_to(source: str) -> Optional[Cone]:
    """The end cone a "clamp:cone_04" source names."""
    if not source.startswith("clamp:"):
        return None
    return parse_cone(source[len("clamp:") :].removeprefix("cone_"))


def _resolve_whole(c: Cone, ranges: Table) -> LimitsResolution:
    """Own row, else the midpoint of the bracketing rows, else the end row."""
    own = ranges.get(cone_key(c))
    if own is not None:
        return LimitsResolution(dict(own), cone_key(c), None)
    cooler, hotter = _bracket(c, ranges)
    if cooler is not None and hotter is not None:
        return LimitsResolution(
            _midpoint(ranges[cone_key(cooler)], ranges[cone_key(hotter)]),
            f"midpoint:{cone_key(cooler)}+{cone_key(hotter)}",
            _midpoint_note(c, cooler, hotter),
        )
    end = cooler if cooler is not None else hotter
    if end is None:
        return _default()
    return LimitsResolution(
        dict(ranges[cone_key(end)]),
        f"clamp:{cone_key(end)}",
        _clamp_note(c, end),
    )


def resolve_limits(c: Optional[Cone], ranges: Optional[Table]) -> LimitsResolution:
    """The limits row `c` is judged against, where it came from, and its notice.

    No cone, or no table, gives the built-in cone-10 ranges. A half cone takes
    the midpoint of the rows its two whole neighbours resolve to; when both
    clamp to one row, it takes that row.
    """
    if c is None or not ranges:
        return _default()
    if not c.half:
        return _resolve_whole(c, ranges)
    cooler, hotter = _cooler_neighbour(c), _hotter_neighbour(c)
    below, above = _resolve_whole(cooler, ranges), _resolve_whole(hotter, ranges)
    if below.source == above.source:
        end = _clamped_to(below.source)
        note = _clamp_note(c, end) if end is not None else None
        return LimitsResolution(dict(below.formulas), below.source, note)
    return LimitsResolution(
        _midpoint(below.formulas, above.formulas),
        f"midpoint:{cone_key(cooler)}+{cone_key(hotter)}",
        _midpoint_note(c, cooler, hotter),
    )
