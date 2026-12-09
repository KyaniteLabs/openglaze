"""A name holding markup renders as text and creates no element (SE07-F001).

Security finding SE07-F001: a glaze or combination name such as
``Lab <img src=x onerror=…> Name`` was parsed as markup by the combination
panel and the Studio lab-queue board, so the handler ran in the browser of
everyone who opened them. ``tests/test_frontend_markup_escape.py`` checks the
source (every interpolation goes through ``escapeHTML()``); this file checks
the behaviour in a real browser on the three surfaces the ruling names (the
combination panel, the studio board and the grid of glazes) and on the glaze
autocomplete, which lists names as a user types.

The test needs Playwright for Python with Chromium
(``pip install playwright && playwright install chromium``) and is skipped
where neither is installed. CI installs no browser, so there it is skipped;
``tests/test_frontend_markup_escape.py`` is the gate that runs on every PR.
"""

import json
import threading
import urllib.error
import urllib.request
from unittest.mock import patch

import pytest

pytest.importorskip(
    "playwright.sync_api",
    reason="Playwright for Python is not installed (pip install playwright "
    "&& playwright install chromium); the source gate is "
    "tests/test_frontend_markup_escape.py",
)

IP_COUNTER = iter(range(1, 250))

# The same payload Security planted: a name that is also an image tag with an
# inline handler. When it is parsed as markup, ``window.__xss`` becomes 1.
NAME = 'Lab <img src=x onerror="window.__xss=1"> Name'
ATTACKER = "Evil <img src=x onerror=window.__xss=1>"  # display names cap at 50


def _ip() -> str:
    # The rate limiter is a process-global singleton bucketed by client IP;
    # give each test its own bucket (see tests/test_lab_queue_access.py).
    return f"10.44.0.{next(IP_COUNTER)}"


@pytest.fixture
def base_url(test_db_path):
    """The real app, served on a loopback port, with a hostile name seeded."""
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


def _api(base_url, method, path, payload=None, token=None):
    headers = {
        "Content-Type": "application/json",
        "X-Forwarded-For": _ip(),
    }
    if token:
        headers["Authorization"] = f"Bearer {token}"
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


def _seed(base_url):
    """Plant the hostile glaze and combination; return ids and an invite."""
    glaze_status, _ = _api(
        base_url,
        "POST",
        "/api/glazes",
        {
            "name": NAME,
            "family": "Clears",
            "color": "Clear",
            "hex": "#dfe7ea",
            "recipe": '{"SiO2": 60, "Al2O3": 12, "CaO": 20}',
            "cone": "6",
        },
    )
    combo_status, combo = _api(
        base_url,
        "POST",
        "/api/combinations",
        {
            "base": "Carbon Trap Shino",
            "top": NAME,
            "type": "user-prediction",
            "stage": "idea",
            "prediction_grade": "unknown",
            "risk": "low",
        },
    )
    assert glaze_status == 201 and combo_status == 201, (glaze_status, combo_status)

    # An attacker who owns a studio and has claimed the combination, so the
    # board also renders "Claimed by <attacker display name>".
    _, attacker = _api(
        base_url, "POST", "/api/auth/simple-login", {"display_name": ATTACKER}
    )
    _, studio = _api(
        base_url, "POST", "/api/studios", {"name": "Board Studio"}, attacker["token"]
    )
    claim_status, _ = _api(
        base_url,
        "POST",
        f"/api/studios/{studio['id']}/lab-queue/{combo['id']}/claim",
        token=attacker["token"],
    )
    assert claim_status == 201, claim_status
    return combo["id"], studio["invite_code"]


def _open(base_url, block_cdn=False):
    from playwright.sync_api import Error as BrowserError
    from playwright.sync_api import sync_playwright

    manager = sync_playwright().start()
    browser = manager.chromium.launch()
    context = browser.new_context(viewport={"width": 1440, "height": 1000})
    # Only requests to the app under test carry the rate-limit bucket. A
    # context-wide header would also reach the CDN and fail its CORS check,
    # which no real browser does.
    client_ip = _ip()

    def same_origin_headers(route):
        if block_cdn and "cdn.jsdelivr.net" in route.request.url:
            route.abort()
        elif route.request.url.startswith(base_url):
            route.continue_(
                headers={**route.request.headers, "X-Forwarded-For": client_ip}
            )
        else:
            route.continue_()

    context.route("**/*", same_origin_headers)
    page = context.new_page()
    page.errors = []
    page.on("pageerror", lambda exc: page.errors.append(str(exc)[:200]))
    page.on(
        "console",
        lambda msg: (
            page.errors.append(f"{msg.type}: {msg.text[:200]}")
            if msg.type in ("error", "warning")
            else None
        ),
    )
    page.goto(base_url, wait_until="networkidle")
    # Callables, not strings: the page's CSP forbids eval, which Playwright
    # uses for string predicates, and the app must work under that CSP.
    page.wait_for_selector(".combo-card", timeout=30000)
    # The sanitizer comes from a CDN. When it is slow or missing every sink
    # takes the text fallback; only the grid, which cannot render without it,
    # skips (that is master's behaviour too).
    # A function-form string is compiled by Playwright without page eval, so
    # the page's CSP (no unsafe-eval) is respected; a bare expression is not.
    try:
        page.wait_for_function("() => typeof DOMPurify !== 'undefined'", timeout=20000)
        page.purify_loaded = True
    except BrowserError:
        page.purify_loaded = False
    return manager, browser, page


def _wait_for_board(page, timeout=30000):
    """The studio board lists the claimed combination once the member has
    joined. A missing card is reported with what the page did show."""
    from playwright.sync_api import Error as BrowserError

    try:
        page.wait_for_selector("#lab-queue-container .lab-queue-card", timeout=timeout)
    except BrowserError:
        shown = page.evaluate("""() => ({
                container: (document.querySelector('#lab-queue-container') || {}).innerHTML,
                studio: [...document.querySelectorAll('#studio-view .error')]
                    .map((e) => e.textContent),
            })""")
        raise AssertionError(
            {
                "board_html_tail": str(shown["container"])[-600:],
                "errors": shown["studio"],
                "page": page.errors[-6:],
            }
        )


def _assert_name_is_text(page, root_selector, *expected_texts):
    state = page.evaluate(
        """([root, texts]) => {
            const el = document.querySelector(root);
            return {
                has_texts: texts.map((t) => el.textContent.includes(t)),
                created: document.querySelectorAll('img[src="x"], [onerror]').length,
                handler_ran: Boolean(window.__xss),
            };
        }""",
        [root_selector, list(expected_texts)],
    )
    assert state["has_texts"] == [True] * len(expected_texts), state
    assert state["created"] == 0, f"the name created {state['created']} element(s)"
    assert not state["handler_ran"], "the handler in the name ran"


def test_panel_renders_the_name_as_text(base_url):
    combo_id, _ = _seed(base_url)
    manager, browser, page = _open(base_url)
    try:
        page.click(f'.combo-card[data-id="{combo_id}"]')
        page.wait_for_selector(".combo-detail-panel", timeout=15000)
        page.wait_for_timeout(500)  # let the formula fetch and any handler run
        _assert_name_is_text(page, ".combo-detail-panel", NAME)
    finally:
        browser.close()
        manager.stop()


def test_studio_board_renders_the_names_as_text_without_sanitizer(base_url):
    _, invite_code = _seed(base_url)
    manager, browser, page = _open(base_url, block_cdn=True)
    try:
        assert not page.purify_loaded, "test must exercise the no-CDN fallback"
        page.click('[data-view="studio"]')
        page.fill("#studio-display-name", "Member")
        page.click("#studio-login-btn")
        page.wait_for_selector("#join-studio-code", timeout=15000)
        page.fill("#join-studio-code", invite_code)
        page.click("#join-studio-btn")
        _wait_for_board(page)
        page.wait_for_timeout(500)
        _assert_name_is_text(
            page, "#lab-queue-container", NAME, f"Claimed by {ATTACKER}"
        )
    finally:
        browser.close()
        manager.stop()


def test_glaze_autocomplete_renders_the_name_as_text(base_url):
    _seed(base_url)
    manager, browser, page = _open(base_url)
    try:
        # Typing in the new-combination form lists every matching glaze name.
        page.evaluate("openCreateModal()")
        page.fill("#top-glaze-autocomplete .autocomplete-input", "Lab")
        page.wait_for_selector(
            "#top-glaze-autocomplete .autocomplete-item", timeout=15000
        )
        page.wait_for_timeout(300)
        _assert_name_is_text(page, "#top-glaze-autocomplete", NAME)
        # The match is still highlighted.
        assert (
            page.locator("#top-glaze-autocomplete .autocomplete-highlight").count() == 1
        )
    finally:
        browser.close()
        manager.stop()


def test_glaze_grid_renders_the_name_as_text(base_url):
    _seed(base_url)
    manager, browser, page = _open(base_url, block_cdn=True)
    try:
        assert not page.purify_loaded, "test must exercise the no-CDN fallback"
        page.evaluate("switchView('glazes')")
        page.wait_for_selector(".glaze-detail-card", timeout=15000)
        _assert_name_is_text(page, "#canvas", NAME)
    finally:
        browser.close()
        manager.stop()
