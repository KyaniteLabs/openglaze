"""Names are text: stored glaze and combination names must never be parsed as markup.

Security finding SE07-F001: a name such as ``Lab <img src=x onerror=...>`` was
interpolated straight into ``innerHTML`` in the combination panel and the studio
lab-queue board, so it ran script in the browser of anyone who opened the panel.

Two contracts guard the fix:

1. Every ``${...}`` inside an HTML template literal of a guarded component is
   either wrapped in ``escapeHTML()`` or is one of the listed literal producers
   (badge classes, loop variables, structural ``map``/``join`` calls whose own
   interpolations are checked the same way).
2. ``safeHTML()`` in app.js is the only sanitizer entry point: components do not
   call ``DOMPurify`` directly. Trusted templates keep their already-escaped
   structure without the optional CDN; rich assistant output falls back to text.

``tests/test_names_as_text_browser.py`` proves the behaviour in a real browser
where Playwright is installed; CI has no browser, so this file is the gate that
runs on every PR.

Run ``python tests/test_frontend_markup_escape.py`` to print the interpolations
that are currently allowed raw, so the list below can be refreshed deliberately.
"""

import re
from bisect import bisect_right
from pathlib import Path

import pytest

FRONTEND = Path(__file__).resolve().parents[1] / "frontend" / "scripts"

# Components that build HTML from names typed by other people.
GUARDED = (
    "components/ComboDetailPanel.js",
    "components/LabQueueBoard.js",
    "components/StudioPanel.js",
    "components/GamificationPanel.js",
    "components/PredictionMarket.js",
    "components/KamaPanel.js",
    "components/GlazeAutocomplete.js",
    "components/FiringLogForm.js",
    "components/ProgressTracker.js",
    "PhotoGallery.js",
    "app.js",
)

# Interpolations allowed raw inside HTML templates because everything around
# their nested groups is literal source text (badge classes, loop variables,
# claim-state switches). Keys are skeletons: the expression with each nested
# ``${...}`` replaced by ``§`` and whitespace collapsed. Nested groups are
# checked as their own interpolations.
LITERAL_PRODUCERS = {
    # ComboDetailPanel: type badge and food-safety badge built from fixed
    # strings; ``w`` loops over _getWarnings(), which returns escaped strings.
    "combo.type === 'proven' ? '<span class=\"badge badge-proven\">Proven</span>' :"
    " '<span class=\"badge badge-hypothesis\">Hypothesis</span>'",
    "foodSafety.badge",
    "w",
    # LabQueueBoard: risk badge and the claim/release button block; every
    # name inside them goes through escapeHTML().
    "combo.risk ? `<span class=\"badge badge-risk-§\">§ risk</span>` : ''",
    "isMine ? 'Claimed by you' : `Claimed by §`",
    "claim.claimed_at ? ` — §` : ''",
    'isMine ? ` <div class="lab-queue-actions"> <button class="btn btn-primary'
    ' btn-small lab-complete-btn" data-id="§">Complete Test</button> <button'
    ' class="btn btn-secondary btn-small lab-release-btn" data-id="§">Release'
    "</button> </div> ` : ''",
    'isClaimed ? ` <div class="lab-claim-status"> § § </div> § ` : ` <div'
    ' class="lab-queue-actions"> <button class="btn btn-primary btn-small'
    ' lab-claim-btn" data-id="§">Claim</button> </div> `',
    # StudioPanel: one list item per member, names escaped inside.
    'members.map(m => ` <li> <span class="member-name">§</span> <span'
    " class=\"member-role\">§</span> </li> `).join('')",
    # GamificationPanel: streak decoration chosen from fixed strings.
    "streak >= 3 ? 'gam-streak-fire' : ''",
    "streak >= 3 ? ' 🔥' : ''",
    # PredictionMarket: parseInt() of the combination id.
    "parseInt(c.id)",
    # FiringLogForm: one star button per value 1 to 5; the loop variable is
    # escaped inside.
    '[1,2,3,4,5].map(i => `<button class="star" data-value="§">&#9733;</button>`)'
    ".join('')",
    # PhotoGallery: a rating is a number of literal stars.
    "'★'.repeat(photo.rating)",
    "'☆'.repeat(5 - photo.rating)",
    "photo.rating ? `<div class=\"photo-gallery-rating\">§§</div>` : ''",
    "photo.rating ? ' — ' + '★'.repeat(photo.rating) : ''",
}


def normalise(expr: str) -> str:
    return re.sub(r"\s+", " ", expr.strip())


def skeleton(expr: str) -> str:
    """Expression with every ``${...}`` group at any depth replaced by ``§``.

    Every group is checked as its own interpolation, so the skeleton only has
    to prove that everything around the groups is literal source text.
    """
    out = []
    i = 0
    while i < len(expr):
        ch = expr[i]
        if expr.startswith("${", i):
            i = _matching_brace(expr, i + 2)
            out.append("§")
            continue
        if ch == "`":
            body, i = _strip_template(expr, i)
            out.append(body)
            continue
        if ch in "'\"":
            end = _skip_literal(expr, i, ch)
            out.append(expr[i:end])
            i = end
            continue
        out.append(ch)
        i += 1
    return re.sub(r"\s+", " ", "".join(out).strip())


def _strip_template(text: str, i: int):
    """Backtick literal at ``i`` with its ``${...}`` groups replaced by ``§``."""
    out = ["`"]
    i += 1
    while i < len(text):
        ch = text[i]
        if ch == "\\":
            out.append(text[i : i + 2])
            i += 2
            continue
        if ch == "`":
            out.append("`")
            return "".join(out), i + 1
        if text.startswith("${", i):
            i = _matching_brace(text, i + 2)
            out.append("§")
            continue
        out.append(ch)
        i += 1
    return "".join(out), i


def _skip_literal(text: str, i: int, quote: str) -> int:
    """Index just past the literal starting at ``i`` (quotes or backticks)."""
    i += 1
    while i < len(text):
        ch = text[i]
        if ch == "\\":
            i += 2
            continue
        if ch == quote:
            return i + 1
        if quote == "`" and text.startswith("${", i):
            i = _matching_brace(text, i + 2)
            continue
        i += 1
    return i


def _matching_brace(text: str, i: int) -> int:
    """Index just past the ``}`` that closes the ``${`` before ``i``."""
    depth = 0
    while i < len(text):
        ch = text[i]
        if ch in "'\"`":
            i = _skip_literal(text, i, ch)
            continue
        if ch == "{":
            depth += 1
        elif ch == "}":
            if depth == 0:
                return i + 1
            depth -= 1
        i += 1
    return i


class _Walker:
    """Collect template literals and ``${...}`` interpolations from JS source."""

    def __init__(self, source: str):
        self.src = source
        self.newlines = [i for i, c in enumerate(source) if c == "\n"]
        self.templates = []  # dicts: own_lt, nested_html
        self.interps = []  # (line, expr, chain-of-template-ids)
        self._tpl_stack = []
        self._walk(0, len(source), "code")

    def line(self, idx: int) -> int:
        return bisect_right(self.newlines, idx) + 1

    def _skip_string(self, i: int, quote: str) -> int:
        src = self.src
        i += 1
        while i < len(src) and src[i] != quote:
            i += 2 if src[i] == "\\" else 1
        return i + 1

    def _walk(self, i: int, end: int, mode: str) -> int:
        """Scan from ``i``; return the index just past the closing token."""
        src = self.src
        depth = 0
        while i < end:
            ch = src[i]
            if src.startswith("//", i):
                nl = src.find("\n", i)
                i = end if nl == -1 else nl + 1
                continue
            if src.startswith("/*", i):
                close = src.find("*/", i + 2)
                i = end if close == -1 else close + 2
                continue
            if mode == "tpl":
                if ch == "\\":
                    i += 2
                    continue
                if ch == "`":
                    return i + 1
                if ch == "<":
                    self._tpl_stack[-1]["own_lt"] = True
                if src.startswith("${", i):
                    start = i + 2
                    close = self._walk(start, end, "code")
                    expr = src[start : close - 1]
                    chain = tuple(t["id"] for t in self._tpl_stack)
                    self.interps.append((self.line(start), expr, chain))
                    i = close
                    continue
                i += 1
                continue
            # code mode
            if ch in "'\"":
                i = self._skip_string(i, ch)
                continue
            if ch == "`":
                tpl = {"id": len(self.templates), "own_lt": False, "nested_html": False}
                self.templates.append(tpl)
                self._tpl_stack.append(tpl)
                i = self._walk(i + 1, end, "tpl")
                self._tpl_stack.pop()
                if tpl["own_lt"] or tpl["nested_html"]:
                    if self._tpl_stack:
                        self._tpl_stack[-1]["nested_html"] = True
                continue
            if ch == "{":
                depth += 1
            elif ch == "}":
                if depth == 0:
                    return i + 1
                depth -= 1
            i += 1
        return i

    def is_html(self, tpl_id: int) -> bool:
        tpl = self.templates[tpl_id]
        return tpl["own_lt"] or tpl["nested_html"]

    def raw_interpolations(self):
        """(line, expr) for interpolations that sit inside an HTML template."""
        for line, expr, chain in self.interps:
            if any(self.is_html(t) for t in chain):
                yield line, expr


def _source(name: str) -> str:
    return (FRONTEND / name).read_text(encoding="utf-8")


def _offenders(name: str):
    walker = _Walker(_source(name))
    for line, expr in walker.raw_interpolations():
        norm = normalise(expr)
        if norm.startswith("escapeHTML(") or skeleton(expr) in LITERAL_PRODUCERS:
            continue
        yield f"{name}:{line}: ${{{norm[:100]}}}"


@pytest.mark.parametrize("name", GUARDED)
def test_every_interpolation_in_html_templates_is_escaped(name):
    found = list(_offenders(name))
    assert not found, "raw interpolation of stored data into markup:\n" + "\n".join(
        found
    )


def test_guarded_files_point_at_the_escape_helper():
    # Keeps the contract discoverable: a new component copying the pattern
    # carries the pointer to this test with it.
    for name in ("components/ComboDetailPanel.js", "components/LabQueueBoard.js"):
        head = _source(name).split("*/", 1)[0]
        assert "escapeHTML()" in head, name


def test_autocomplete_highlight_escapes_the_name():
    # highlightMatch() builds its string by concatenation, which the walker
    # above cannot see, so check it directly: every piece of the name goes
    # through escapeHTML() and only the highlight tag is markup.
    src = _source("components/GlazeAutocomplete.js")
    body = src[src.index("highlightMatch(text, query) {") :]
    body = body[: body.index("\n    }\n")]
    assert "return text;" not in body
    for piece in (
        "text.slice(0, idx)",
        "text.slice(idx, idx + query.length)",
        "text.slice(idx + query.length)",
    ):
        assert f"escapeHTML({piece})" in body, piece
    assert body.count("<strong") == 1 and "<img" not in body


def test_swatch_colours_are_hex_only():
    # A style attribute takes a colour and nothing else.
    app = _source("app.js")
    body = app[app.index("function safeColor(") :]
    body = body[: body.index("\n}\n")]
    assert "/^#[0-9a-f]{3,8}$/i.test(hex)" in body
    offenders = []
    for name in ("app.js", "components/ComboDetailPanel.js"):
        for n, text in enumerate(_source(name).splitlines(), 1):
            if (
                "background-color: ${" in text
                and "safeColor(" not in text
                and "_swatchColor(" not in text
            ):
                offenders.append(f"{name}:{n}")
    assert not offenders, "swatch colour not passed through safeColor(): " + ", ".join(
        offenders
    )


def test_dompurify_is_only_called_from_safehtml():
    offenders = []
    for path in sorted(FRONTEND.rglob("*.js")):
        for n, text in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if "DOMPurify.sanitize(" in text and path.name != "app.js":
                offenders.append(f"{path.relative_to(FRONTEND)}:{n}")
    assert not offenders, "direct DOMPurify call with unsafe fallback: " + ", ".join(
        offenders
    )


def _safehtml_body(app: str) -> str:
    start = app.index("function safeHTML(")
    return app[start : app.index("\n}\n", start) + 3]


def test_safehtml_keeps_trusted_templates_and_text_fallback_for_rich_output():
    app = _source("app.js")
    assert len(re.findall(r"^function safeHTML\(", app, re.M)) == 1
    body = _safehtml_body(app)
    assert "if (!rich) return str;" in body
    assert "el.textContent = str;" in body
    assert "return el.innerHTML;" in body
    for tag in ("'option'", "'button'"):
        assert tag in body


def test_index_html_pins_dompurify_with_an_integrity_hash():
    """The sanitizer script is pinned to one version and a sha384 hash, so a
    changed build at the CDN is refused instead of silently trusted."""
    html = (FRONTEND.parent / "index.html").read_text(encoding="utf-8")
    tags = re.findall(r"<script[^>]*dompurify[^>]*>", html)
    assert len(tags) == 1, tags
    tag = tags[0]
    assert re.search(r"dompurify@\d+\.\d+\.\d+/dist/purify\.min\.js", tag), tag
    assert not re.search(r"dompurify@3/", tag), tag
    # sha384 is 48 bytes, which is 64 base64 characters without padding.
    assert re.search(r'integrity="sha384-[A-Za-z0-9+/]{64}"', tag), tag
    assert 'crossorigin="anonymous"' in tag, tag


def test_index_html_pins_marked_with_an_integrity_hash():
    html = (FRONTEND.parent / "index.html").read_text(encoding="utf-8")
    tags = re.findall(r"<script[^>]*marked[^>]*>", html)
    assert len(tags) == 1, tags
    tag = tags[0]
    assert "marked@15.0.12/marked.min.js" in tag, tag
    assert re.search(r'integrity="sha384-[A-Za-z0-9+/]{64}"', tag), tag
    assert 'crossorigin="anonymous"' in tag, tag


def test_escapehtml_escapes_markup_characters():
    app = _source("app.js")
    body = app[app.index("function escapeHTML(") :]
    body = body[: body.index("\n}\n")]
    assert "/[&<>\"']/g" in body
    for entity in ("&amp;", "&lt;", "&gt;", "&quot;", "&#39;"):
        assert f"'{entity}'" in body, entity


if __name__ == "__main__":
    for _name in GUARDED:
        print(f"== {_name}")
        for _line, _expr in _Walker(_source(_name)).raw_interpolations():
            _norm = normalise(_expr)
            if _norm.startswith("escapeHTML("):
                continue
            print(f"{_line}: {skeleton(_expr)!r}")
