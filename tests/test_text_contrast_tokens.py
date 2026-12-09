"""The grey the UI uses for its least important text must stay readable.

WCAG 2.2 AA asks for 4.5:1 between normal-size text and its background.
``--text-tertiary`` was ``#9B9B9B``: 2.39-2.78:1 on every light surface the app
paints, which held the combination panel's release on the whole-page audit
(``p.combo-prediction`` at 2.78:1). The token is now ``#737373`` (4.74:1 on the
white card) and the labels on the two warm tints use the lightest grey that
clears 4.5:1 on each tint.

This file pins that contract in the tokens and the rules that use them, so it
runs in CI without a browser. It is a floor, not the whole measurement: which
surfaces really paint these colours was measured in a real browser on the
change that introduced the test.
"""

import re
from pathlib import Path

import pytest

STYLES = Path(__file__).resolve().parents[1] / "frontend" / "styles"
AA_NORMAL_TEXT = 4.5
_HEX = r"#[0-9A-Fa-f]{6}"


def _luminance(color: str) -> float:
    """Relative luminance of a ``#RRGGBB`` colour (WCAG 2.x definition)."""
    channels = [int(color[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    linear = [
        c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels
    ]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast_ratio(foreground: str, background: str) -> float:
    """WCAG 2.x contrast ratio between two ``#RRGGBB`` colours."""
    lighter, darker = sorted(
        (_luminance(foreground), _luminance(background)), reverse=True
    )
    return (lighter + 0.05) / (darker + 0.05)


def tokens() -> dict[str, str]:
    """Custom properties declared on ``:root`` in variables.css."""
    text = (STYLES / "variables.css").read_text(encoding="utf-8")
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL).split("}", 1)[0]
    return dict(re.findall(r"(--[\w-]+)\s*:\s*([^;]+);", text))


def resolve(name: str, values: dict[str, str]) -> str:
    """Follow ``var(--other)`` references until a colour is reached."""
    value = values[name].strip()
    while value.startswith("var("):
        value = values[value[4:-1].split(",")[0].strip()].strip()
    return value


def rule_block(filename: str, selector: str) -> str:
    """Declarations of one rule, looked up by its exact opening line."""
    css = (STYLES / filename).read_text(encoding="utf-8")
    return css.split(selector, 1)[1].split("}", 1)[0]


@pytest.mark.parametrize(
    ("text", "surface", "painted_by"),
    [
        (
            "--text-tertiary",
            "--card",
            "cards, the combination panel, the create modal, table headers",
        ),
        (
            "--text-tertiary-on-cream",
            "--cream",
            "photo-upload hint, Glaze Basics subtitle and table headers",
        ),
        (
            "--text-tertiary-on-cream-dark",
            "--cream-dark",
            "the Kama panel's remove-image button",
        ),
    ],
)
def test_tertiary_text_clears_aa_on_its_surface(
    text: str, surface: str, painted_by: str
) -> None:
    values = tokens()
    ratio = contrast_ratio(resolve(text, values), resolve(surface, values))
    assert (
        ratio >= AA_NORMAL_TEXT
    ), f"{text} on {surface} is {ratio:.2f}:1 and needs {AA_NORMAL_TEXT}:1; it paints {painted_by}"


def test_kama_status_line_clears_aa_on_its_tint() -> None:
    """The status line carries its own literal: its tint has no token to pair with."""
    block = rule_block("components.css", ".kama-status {")
    color = re.search(rf"^\s*color:\s*({_HEX})", block, re.MULTILINE)
    tint = re.search(rf"background:\s*var\(--bg-secondary,\s*({_HEX})\)", block)
    assert (
        color and tint
    ), "the status line should keep its colour and tint side by side"
    ratio = contrast_ratio(color.group(1), tint.group(1))
    assert (
        ratio >= AA_NORMAL_TEXT
    ), f".kama-status is {ratio:.2f}:1 and needs {AA_NORMAL_TEXT}:1"


def test_tertiary_stays_a_lighter_tier_than_secondary() -> None:
    """Darker is readable, but the tiers must not merge: tertiary stays lighter than
    secondary on white, and on the cream tint where a distinct tertiary fits."""
    values = tokens()
    for surface in ("--card", "--cream"):
        background = _luminance(resolve(surface, values))
        tertiary = _luminance(
            resolve(
                (
                    "--text-tertiary-on-cream"
                    if surface == "--cream"
                    else "--text-tertiary"
                ),
                values,
            )
        )
        assert _luminance(resolve("--text-secondary", values)) < tertiary < background


@pytest.mark.parametrize(
    ("filename", "selector", "declaration"),
    [
        ("components.css", ".photo-upload-hint {", "var(--text-tertiary-on-cream)"),
        (
            "components.css",
            ".kama-remove-image {",
            "var(--text-tertiary-on-cream-dark)",
        ),
        ("tips.css", ".tips-subtitle {", "var(--text-tertiary-on-cream)"),
        ("tips.css", ".tips-table th {", "var(--text-tertiary-on-cream)"),
        # the panel's tinted column and badge have no distinct tertiary that clears AA
        (
            "components.css",
            ".combo-detail-glaze-col {",
            "--text-tertiary: var(--text-secondary)",
        ),
        (
            "components.css",
            ".combo-detail-panel .badge-food-unknown {",
            "--text-tertiary: var(--text-secondary)",
        ),
    ],
)
def test_text_on_the_warm_tints_uses_the_tinted_values(
    filename: str, selector: str, declaration: str
) -> None:
    """These rules sit on a tint where the app-wide grey is under 4.5:1 (measured
    4.44:1 on cream, 4.07:1 on cream-dark), so they must not fall back to it."""
    assert declaration in rule_block(
        filename, selector
    ), f"{selector} in {filename} lost its tinted value"
