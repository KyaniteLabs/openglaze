"""The combination panel's formula cards: layout rule, card order, role labels and two accessibility facts.

What went wrong, and what these checks pin:

* Overflow. The one-column rule was a viewport media query, but the panel is 480 px wide from a 768 px
  viewport up and as wide as the screen below that. So on viewports 481 px and wider two columns were
  forced into a 464 px scroll box against 507 px of content. The grid now asks the panel itself how wide
  it is (a container query on ``.combo-detail-panel``), and its two columns cannot be pushed wider than
  their share (``minmax(0, 1fr)``).
* Order. Each formula reply was filed under its glaze's name as it arrived, and the first reply back took
  the left column, so the two cards changed places between loads. Replies are now filed under their
  glaze's place in a list built in the combination's own order (base, then top), and each card carries a
  role label so the reader knows which is which.
* The panel's close button is a 24 x 24 px target at the smallest, with a name that says what it does.
* The page has one main heading: the brand in the header.

CI runs no browser, so this file reads the source. The behaviour is measured in a real browser by
``tests/test_combo_panel_layout_browser.py``, which needs Playwright and is skipped where it is not
installed.
"""

import re
from pathlib import Path

FRONTEND = Path(__file__).resolve().parent.parent / "frontend"
CSS = (FRONTEND / "styles" / "components.css").read_text()
JS = (FRONTEND / "scripts" / "components" / "ComboDetailPanel.js").read_text()
INDEX = (FRONTEND / "index.html").read_text()


def _rules(css, context=""):
    """Every rule as (context, prelude, body). An at-rule's body is walked with the at-rule as its context."""
    css = re.sub(r"/\*.*?\*/", "", css, flags=re.S)
    css = re.sub(r"^@(import|charset|namespace)[^;]*;", "", css, flags=re.M)
    pos = 0
    while True:
        opens = css.find("{", pos)
        if opens == -1:
            return
        depth, closes = 1, opens + 1
        while depth and closes < len(css):
            depth += (css[closes] == "{") - (css[closes] == "}")
            closes += 1
        prelude, body = css[pos:opens].strip(), css[opens + 1 : closes - 1]
        if prelude.startswith("@") and ";" not in prelude:
            yield from _rules(body, prelude)
        else:
            yield context, " ".join(prelude.split()), body
        pos = closes


def _declarations(body):
    found = {}
    for line in body.split(";"):
        if ":" in line:
            name, value = line.split(":", 1)
            found[name.strip()] = " ".join(value.split())
    return found


def _rule_for(selector):
    """Declarations of the top-level rule whose selector list has ``selector``."""
    return next(
        _declarations(body)
        for context, prelude, body in _rules(CSS)
        if context == "" and selector in [s.strip() for s in prelude.split(",")]
    )


def test_the_grid_asks_the_panel_how_wide_it_is():
    # Without this the container query below has no container to ask.
    assert _rule_for(".combo-detail-panel")["container-type"] == "inline-size"

    column_rules = [  # (context, columns) for every rule that sets the grid's columns
        (context, _declarations(body).get("grid-template-columns"))
        for context, prelude, body in _rules(CSS)
        if ".combo-umf-grid" in [s.strip() for s in prelude.split(",")]
        and "grid-template-columns" in body
    ]
    at_top_level = [value for context, value in column_rules if context == ""]
    in_a_container = [
        (context, value)
        for context, value in column_rules
        if context.startswith("@container")
    ]
    in_a_viewport_media_query = [
        value for context, value in column_rules if context.startswith("@media")
    ]
    assert at_top_level == ["repeat(2, minmax(0, 1fr))"], column_rules
    # One column when the panel is narrow: asked of the panel, as a max-width condition.
    assert len(in_a_container) == 1, column_rules
    assert re.search(
        r"@container\s*\(\s*max-width\s*:", in_a_container[0][0]
    ), in_a_container
    assert in_a_container[0][1] == "minmax(0, 1fr)", in_a_container
    # ... and never again of the viewport: the panel's width does not follow it.
    assert in_a_viewport_media_query == [], column_rules


def test_each_card_carries_its_role():
    render = JS[
        JS.index("_renderUMF(glazes, results) {") : JS.index(
            "_formatSurface(prediction) {"
        )
    ]
    # The card with a formula and the card without one both start with the name and the role label.
    assert (
        render.count('<div class="combo-umf-card">')
        == render.count('<div class="combo-umf-card-head">')
        == 2
    )
    assert (
        render.count('<span class="combo-detail-role">${escapeHTML(role)}</span>') == 2
    )
    # A glaze that is in both roles is labelled so, not as the base glaze only.
    assert "'Base + Top'" in render


def test_replies_are_kept_in_the_combinations_order():
    # The list is the combination's own order: base first, then top.
    assert re.search(r"for \(const glaze of \[this\.baseGlaze, this\.topGlaze\]\)", JS)
    # A reply is filed under its glaze's place in that list, not under its name as it arrives.
    assert re.search(r"const results = new Array\(glazes\.length\)", JS)
    assert re.search(r"results\[i\] = ", JS)
    assert not re.search(r"results\[name\] = ", JS)
    # ... and the cards are written out in that order.
    assert "this._renderUMF(glazes, results)" in JS
    assert "Object.entries(results)" not in JS
    assert "for (const [name, data] of" not in JS


def test_close_button_is_a_named_24px_target():
    close = _rule_for(".combo-detail-close")
    assert close["min-width"] == "24px" and close["min-height"] == "24px", close
    # "×" read aloud is "times"; the button closes the panel.
    assert '<button class="combo-detail-close" aria-label="Close">' in JS


def test_the_page_has_one_main_heading():
    assert INDEX.count("<h1") == 1, INDEX.count("<h1")
    assert '<h1 class="logo">' in INDEX
