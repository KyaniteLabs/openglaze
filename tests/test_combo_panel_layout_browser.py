"""The combination panel in a real browser: the formula grid fits the panel at every measured width, the
cards keep the combination's order whichever reply comes last, and the open panel meets WCAG 2.2 AA for its
text, its close button and the page's main heading.

``tests/test_combo_panel_layout.py`` reads the source for the same facts; this file measures them, on the
real app, with the same four lab glazes and two combinations the defect was measured with. It needs
Playwright for Python with Chromium (``pip install playwright && playwright install chromium``) and is
skipped where neither is installed. CI installs no browser, so there it is skipped.
"""

import json
import re
import threading
import urllib.error
import urllib.request
from unittest.mock import patch

import pytest

pytest.importorskip(
    "playwright.sync_api",
    reason="Playwright for Python is not installed (pip install playwright "
    "&& playwright install chromium); the gate that runs on every PR is "
    "tests/test_combo_panel_layout.py",
)

IP_COUNTER = iter(range(1, 250))

BASE, TOP = "Lab Base Cone 04", "Lab Top No Cone"
COMBO = f"{TOP} over {BASE}"
SAME_GLAZE = f"{TOP} over {TOP}"
IRON_BASE, COPPER_TOP = "Lab Iron Base Cone 6", "Lab Copper Top Cone 6"
# Warnings from the combination and from each glaze, the compatibility check, a "Not Food Safe" badge.
WARNINGS_COMBO = f"{COPPER_TOP} over {IRON_BASE}"

# The eight viewport widths the defect was measured at, smallest last. The 1 px sweep between them is
# kept on the card, not here: it is a minute of page loads for one number.
WIDTHS = [1440, 1024, 768, 600, 481, 480, 390, 320]

HOLD_MS = 300
# Holds one glaze's formula reply back after it has arrived, so it is the last to land whatever the server
# does. It runs before the page's own scripts, so the app's fetch is wrapped from its first call.
HOLD_REPLY = """
(() => {
    const held = %s;
    const original = window.fetch;
    window.fetch = async (input, init) => {
        const url = typeof input === 'string' ? input : input.url;
        const reply = await original(input, init);
        if (url.includes('/umf') && decodeURIComponent(url).includes(held)) {
            await new Promise((resolve) => setTimeout(resolve, %d));
        }
        return reply;
    };
})();
"""

GRID_READY = """
(minCards) => {
    const grid = document.querySelector('.combo-detail-panel .combo-umf-grid');
    return !!grid && getComputedStyle(grid).display === 'grid' && grid.children.length >= minCards;
}
"""

MEASURE = """
() => {
    const panel = document.querySelector('.combo-detail-panel');
    const scroll = panel.querySelector('.combo-detail-scroll');
    const grid = panel.querySelector('.combo-umf-grid');
    return {
        clientWidth: scroll.clientWidth,
        scrollWidth: scroll.scrollWidth,
        panelRight: panel.getBoundingClientRect().right,
        columns: getComputedStyle(grid).gridTemplateColumns.split(' ').length,
        cards: [...grid.children].map((card) => ({
            name: card.querySelector('h4').textContent.trim(),
            role: (card.querySelector('.combo-detail-role') || {}).textContent
                ? card.querySelector('.combo-detail-role').textContent.trim()
                : null,
            left: card.getBoundingClientRect().left,
            right: card.getBoundingClientRect().right,
        })),
    };
}
"""

# Every rendered text node inside the panel with its contrast against its effective background. The colour
# maths is WCAG's: relative luminance, then (lighter + 0.05) / (darker + 0.05); 4.5:1 for text, 3:1 for large.
CONTRAST = """
() => {
    const panel = document.querySelector('.combo-detail-panel');
    const parse = (c) => {
        const m = c.match(/rgba?\\(([^)]+)\\)/);
        if (!m) return null;
        const p = m[1].split(/[ ,/]+/).filter(Boolean).map(Number);
        return { r: p[0], g: p[1], b: p[2], a: p.length > 3 ? p[3] : 1 };
    };
    const luminance = ({ r, g, b }) => {
        const f = (x) => {
            x /= 255;
            return x <= 0.03928 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4;
        };
        return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
    };
    const blend = (fg, bg) => ({
        r: fg.r * fg.a + bg.r * (1 - fg.a),
        g: fg.g * fg.a + bg.g * (1 - fg.a),
        b: fg.b * fg.a + bg.b * (1 - fg.a),
        a: 1,
    });
    const ratio = (a, b) => {
        const [light, dark] = [luminance(a), luminance(b)].sort((x, y) => y - x);
        return (light + 0.05) / (dark + 0.05);
    };
    const background = (el) => {
        for (let e = el; e; e = e.parentElement) {
            const c = parse(getComputedStyle(e).backgroundColor);
            if (c && c.a > 0) {
                if (c.a === 1) return c;
                const outer = background(e.parentElement || document.body);
                return blend(c, outer);
            }
        }
        return { r: 255, g: 255, b: 255, a: 1 };
    };
    const rows = [];
    const walker = document.createTreeWalker(panel, NodeFilter.SHOW_TEXT);
    for (let node; (node = walker.nextNode()); ) {
        const text = node.textContent.replace(/\\s+/g, ' ').trim();
        const el = node.parentElement;
        if (!text || !el || !el.getClientRects().length) continue;
        const style = getComputedStyle(el);
        if (style.visibility === 'hidden' || style.display === 'none') continue;
        const fg0 = parse(style.color);
        if (!fg0) continue;
        const bg = background(el);
        const fg = fg0.a === 1 ? fg0 : blend(fg0, bg);
        const value = ratio(fg, bg);
        const size = parseFloat(style.fontSize);
        const large = size >= 24 || (size >= 18.66 && parseInt(style.fontWeight, 10) >= 700);
        const need = large ? 3 : 4.5;
        const cls = typeof el.className === 'string' ? el.className.trim() : '';
        rows.push({
            key: el.tagName.toLowerCase() + (cls ? '.' + cls.split(/\\s+/).join('.') : ''),
            text: text.slice(0, 40),
            color: style.color,
            bg: 'rgb(' + Math.round(bg.r) + ',' + Math.round(bg.g) + ',' + Math.round(bg.b) + ')',
            size,
            ratio: Math.round(value * 100) / 100,
            need,
            pass: value >= need,
        });
    }
    return rows;
}
"""

GLAZES = [
    {
        "name": BASE,
        "cone": "04",
        "recipe": "Nepheline Syenite 40, Silica 10, Whiting 20, Kaolin 30",
    },
    {
        "name": "Lab Lithium Cone 6",
        "cone": "6",
        "recipe": (
            "Nepheline Syenite 30, Lithium Carbonate 10, Silica 10, "
            "Whiting 20, Kaolin 30"
        ),
    },
    {
        "name": TOP,
        "cone": None,
        "recipe": "Custer Feldspar 32, Silica 8, Whiting 15, EPK 35, Dolomite 10",
    },
    # A pair whose panel also carries warnings, a "Not Food Safe" badge and the family line.
    {
        "name": IRON_BASE,
        "cone": "6",
        "family": "Reds",
        "recipe": "Nepheline Syenite 40, Silica 10, Whiting 20, Kaolin 30, Red Iron Oxide 8",
        "chemistry": "High iron 8%, reduction fired",
        "warning": "Runs on vertical surfaces when thick",
        "food_safe": False,
    },
    {
        "name": COPPER_TOP,
        "cone": "6",
        "family": "Shinos",
        "recipe": "Custer Feldspar 60, Nepheline Syenite 15, Ball Clay 25",
        "chemistry": "Copper carbonate 0.5% for hue",
        "warning": "Crawls over non-Shino glazes",
        "food_safe": False,
    },
]
COMBOS = [
    {"base": BASE, "top": TOP},
    {"base": "Lab Lithium Cone 6", "top": TOP},
    {"base": TOP, "top": TOP},
    {"base": IRON_BASE, "top": COPPER_TOP, "type": "user-prediction", "risk": "medium"},
]


def _ip():
    # The rate limiter is a process-global singleton bucketed by client IP; give each call its own bucket.
    return f"10.44.1.{next(IP_COUNTER)}"


@pytest.fixture
def base_url(test_db_path):
    """The real app, served on a loopback port."""
    from server import create_app
    from werkzeug.serving import make_server

    with patch.dict(
        "os.environ",
        {
            "DATABASE_PATH": test_db_path,
            "AI_PROVIDER": "lmstudio",
            "LM_STUDIO_URL": "http://127.0.0.1:9/v1",
            "LM_STUDIO_MODEL": "test-model",
            "TRUSTED_PROXY": "127.0.0.1",
        },
    ):
        app = create_app({"mode": "personal", "database": {"path": test_db_path}})
        server = make_server("127.0.0.1", 0, app, threaded=True)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        url = f"http://127.0.0.1:{server.server_port}"
        try:
            yield url
        finally:
            server.shutdown()
            thread.join(timeout=5)


def _api(base_url, method, path, payload=None, ip=None):
    headers = {"Content-Type": "application/json", "X-Forwarded-For": ip or _ip()}
    req = urllib.request.Request(
        base_url + path,
        data=json.dumps(payload or {}).encode(),
        headers=headers,
        method=method,
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            body = resp.read()
            return resp.status, json.loads(body) if body else None
    except urllib.error.HTTPError as exc:
        return exc.code, None


@pytest.fixture
def page(browser, base_url):
    """A fresh browser page on the real app, with the lab glazes and combinations seeded."""
    # One address of its own for the whole test. The rate limiter is a process-global singleton
    # bucketed by client address: requests made without one draw from the bucket later test files
    # share, and a page load is some thirty requests (see tests/test_names_as_text_browser.py).
    client_ip = _ip()
    for glaze in GLAZES:
        status, _ = _api(base_url, "POST", "/api/glazes", glaze, ip=client_ip)
        assert status == 201, (glaze["name"], status)
    for combo in COMBOS:
        status, _ = _api(base_url, "POST", "/api/combinations", combo, ip=client_ip)
        assert status == 201, (combo, status)

    context = browser.new_context(viewport={"width": 1440, "height": 1000})

    # Only requests to the app under test carry the address. A context-wide header would also reach the
    # CDN and fail its CORS check, which no real browser does.
    def same_origin_headers(route):
        if route.request.url.startswith(base_url):
            route.continue_(
                headers={**route.request.headers, "X-Forwarded-For": client_ip}
            )
        else:
            route.continue_()

    context.route("**/*", same_origin_headers)
    new_page = context.new_page()
    new_page.set_default_timeout(20000)
    yield new_page
    context.close()


@pytest.fixture(scope="module")
def browser():
    from playwright.sync_api import sync_playwright

    manager = sync_playwright().start()
    launched = manager.chromium.launch()
    yield launched
    launched.close()
    manager.stop()


def _height(width):
    return 700 if width <= 481 else 1000 if width >= 1440 else 900


def _open_panel(page, base_url, title=COMBO, hold_back=None):
    if hold_back:
        page.add_init_script(HOLD_REPLY % (json.dumps(hold_back), HOLD_MS))
    page.goto(base_url)
    page.wait_for_selector(".combo-card")
    page.evaluate("document.fonts.ready.then(() => true)")
    title_el = page.locator(
        ".combo-card .combo-title", has_text=re.compile(f"^{re.escape(title)}$")
    )
    title_el.locator("xpath=ancestor::div[contains(@class, 'combo-card')]").click()
    page.wait_for_function(GRID_READY, arg=1 if title == SAME_GLAZE else 2)


@pytest.mark.parametrize("held_back", [BASE, TOP])
def test_cards_keep_the_combinations_order_whichever_reply_comes_last(
    page, base_url, held_back
):
    _open_panel(page, base_url, hold_back=held_back)

    cards = page.evaluate(MEASURE)["cards"]

    assert [(card["name"], card["role"]) for card in cards] == [
        (BASE, "Base"),
        (TOP, "Top"),
    ]


def test_both_columns_fit_the_panel_at_every_measured_width(page, base_url):
    _open_panel(page, base_url)

    for width in WIDTHS:
        page.set_viewport_size({"width": width, "height": _height(width)})
        page.evaluate("new Promise((resolve) => setTimeout(resolve, 50))")
        for where in ("top", "bottom"):
            if where == "bottom":
                page.evaluate(
                    "document.querySelector('.combo-detail-scroll').scrollTop = 1e6"
                )
            measured = page.evaluate(MEASURE)
            assert measured["scrollWidth"] <= measured["clientWidth"], (
                width,
                where,
                measured,
            )
            assert all(
                card["right"] <= measured["panelRight"] + 0.5
                for card in measured["cards"]
            ), (
                width,
                where,
                measured,
            )
        # Two columns wherever the panel is its full 480 px wide; one below that.
        assert measured["columns"] == (1 if width < 480 else 2), (
            width,
            measured["columns"],
        )


def test_a_glaze_in_both_roles_gets_one_card(page, base_url):
    _open_panel(page, base_url, title=SAME_GLAZE)

    cards = page.evaluate(MEASURE)["cards"]

    assert [(card["name"], card["role"]) for card in cards] == [(TOP, "Base + Top")]


def test_close_button_is_a_24px_target_with_a_name_at_both_ends_of_the_scale(
    page, base_url
):
    _open_panel(page, base_url)

    for width in (1440, 320):
        page.set_viewport_size({"width": width, "height": _height(width)})
        box = page.locator(".combo-detail-close").bounding_box()
        assert box["width"] >= 24 and box["height"] >= 24, (width, box)
        # The glyph alone reads as "times": the header's button and the footer's are both named for what they do.
        assert page.get_by_role("button", name="Close", exact=True).count() == 2


def test_the_page_has_one_main_heading(page, base_url):
    _open_panel(page, base_url)

    assert page.get_by_role("heading", level=1, name="OpenGlaze").count() == 1
    assert page.get_by_role("heading", level=1).count() == 1


@pytest.mark.parametrize(
    "title", [COMBO, WARNINGS_COMBO], ids=["plain", "with-warnings"]
)
def test_every_text_pair_in_the_open_panel_reaches_AA(page, base_url, title):
    _open_panel(page, base_url, title=title)

    for width in (1440, 390):
        page.set_viewport_size({"width": width, "height": _height(width)})
        below = [row for row in page.evaluate(CONTRAST) if not row["pass"]]
        assert below == [], (width, below)
