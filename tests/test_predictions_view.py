"""Regression tests for the Predictions sidebar view (audit ledger row 13)."""

import json
import re
import threading
import urllib.request
from pathlib import Path
from unittest.mock import patch

import pytest

ROOT = Path(__file__).resolve().parents[1]
FRONTEND = ROOT / "frontend"


def test_sidebar_views_all_handled_in_switch_view():
    index_html = (FRONTEND / "index.html").read_text(encoding="utf-8")
    app_js = (FRONTEND / "scripts" / "app.js").read_text(encoding="utf-8")

    sidebar_views = re.findall(
        r'class="sidebar-item[^"]*"\s+data-view="([^"]+)"', index_html
    )
    assert "predictions" in sidebar_views

    switch_body = app_js[app_js.index("function switchView(view)") :]
    switch_body = switch_body[: switch_body.index("\n}\n") + 3]

    for view in sidebar_views:
        assert (
            f"view === '{view}'" in switch_body
        ), f"missing switchView branch for {view}"

    assert "renderPredictionsView()" in switch_body


def test_render_predictions_view_clears_studio_and_mounts_market():
    app_js = (FRONTEND / "scripts" / "app.js").read_text(encoding="utf-8")
    switch_body = app_js[app_js.index("function switchView(view)") :]
    switch_body = switch_body[: switch_body.index("\n}\n") + 3]
    assert "if (view !== 'studio' && studioPanel)" in switch_body
    assert "studioPanel.destroy()" in switch_body

    render_fn = app_js[app_js.index("function renderPredictionsView()") :]
    render_fn = render_fn[: render_fn.index("\n}\n") + 3]
    assert "canvas.innerHTML = ''" in render_fn
    assert "emptyState.style.display = 'none'" in render_fn
    assert "new PredictionMarket(canvas)" in render_fn


def test_prediction_market_uses_api_client_and_guards_detached_dom():
    market_js = (FRONTEND / "scripts" / "components" / "PredictionMarket.js").read_text(
        encoding="utf-8"
    )
    api_js = (FRONTEND / "scripts" / "api.js").read_text(encoding="utf-8")
    sw_js = (FRONTEND / "sw.js").read_text(encoding="utf-8")

    assert "this.loadLeaderboard();" in market_js
    assert "_isAttached()" in market_js
    assert "API.getPredictionCombos()" in market_js
    assert "API.createPrediction(" in market_js
    assert "API.getPredictionLeaderboard()" in market_js
    assert "async getPredictionCombos()" in api_js
    assert "async createPrediction(" in api_js
    assert "async getPredictionLeaderboard()" in api_js
    assert "CACHE_NAME = 'openglaze-v5'" not in sw_js
    assert "CACHE_NAME = 'openglaze-v6'" not in sw_js


def _start_server(test_db_path):
    from server import create_app
    from werkzeug.serving import make_server

    env_patch = patch.dict(
        "os.environ",
        {
            "DATABASE_PATH": test_db_path,
            "AI_PROVIDER": "lmstudio",
            "LM_STUDIO_URL": "http://127.0.0.1:9/v1",
            "LM_STUDIO_MODEL": "test-model",
            "TRUSTED_PROXY": "127.0.0.1",
        },
    )
    env_patch.start()
    app = create_app({"mode": "personal", "database": {"path": test_db_path}})
    server = make_server("127.0.0.1", 0, app, threaded=True)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return env_patch, server, thread, f"http://127.0.0.1:{server.server_port}"


def _login_session(base_url):
    req = urllib.request.Request(
        f"{base_url}/api/auth/simple-login",
        data=json.dumps({"display_name": "Pred Tester"}).encode(),
        headers={"Content-Type": "application/json", "X-Forwarded-For": "10.45.0.1"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=10) as resp:
        return json.loads(resp.read())


def test_predictions_view_browser_replaces_studio_and_resets_state(test_db_path):
    playwright_sync = pytest.importorskip(
        "playwright.sync_api",
        reason="Playwright for Python is not installed",
    )
    env_patch, server, thread, base_url = _start_server(test_db_path)
    try:
        session = _login_session(base_url)
        with playwright_sync.sync_playwright() as pw:
            browser = pw.chromium.launch()
            page = browser.new_page(viewport={"width": 1440, "height": 1000})
            errors = []
            page.on("pageerror", lambda exc: errors.append(str(exc)))
            page.on(
                "response",
                lambda r: (
                    errors.append(f"http {r.status}: {r.url}")
                    if r.status >= 400
                    else None
                ),
            )
            token_js = json.dumps(session["token"])
            user_id_js = json.dumps(session["user_id"])
            page.add_init_script(
                f"localStorage.setItem('simple_auth_token', {token_js});"
                f"localStorage.setItem('simple_auth_user_id', {user_id_js});"
            )
            page.goto(base_url, wait_until="domcontentloaded")
            page.wait_for_selector('[data-view="studio"]', timeout=15000)

            page.click('[data-view="studio"]')
            page.wait_for_selector(".studio-panel", timeout=15000)

            page.click('[data-view="predictions"]')
            page.wait_for_selector(".prediction-market", timeout=15000)
            assert page.locator(".studio-panel").count() == 0
            assert page.locator(".pred-title").inner_text() == "Prediction Market"
            page.wait_for_selector("#pred-leaderboard .pred-lb-table", timeout=15000)

            # Trigger stale validation state, navigate away, and verify reset.
            page.click(".pred-submit")
            assert page.locator("#pred-result").is_visible()
            page.click('[data-view="canvas"]')
            page.click('[data-view="predictions"]')
            page.wait_for_selector(".prediction-market", timeout=15000)
            assert not page.locator("#pred-result").is_visible()
            assert errors == []
            browser.close()
    finally:
        server.shutdown()
        thread.join(timeout=5)
        env_patch.stop()
