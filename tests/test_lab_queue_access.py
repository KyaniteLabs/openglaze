"""The studio lab queue is visible to members only.

Security finding SE07-F001: ``GET /api/studios/<id>/lab-queue`` had no login
or membership check, so a page that knew (or guessed) a studio id could render
every combination name stored in the database through the lab-queue board.
The names are now escaped in the browser (tests/test_frontend_markup_escape.py)
and the route answers only to members of that studio.
"""

import json
from unittest.mock import patch

import pytest

IP_COUNTER = iter(range(1, 250))


def _ip() -> str:
    # The rate limiter is a process-global singleton bucketed by client IP and
    # shared with every other test file; give each test its own bucket.
    return f"10.43.0.{next(IP_COUNTER)}"


@pytest.fixture
def app(test_db_path):
    with patch.dict(
        "os.environ",
        {
            "DATABASE_PATH": test_db_path,
            "AI_PROVIDER": "lmstudio",
            "LM_STUDIO_URL": "http://127.0.0.1:9/v1",
            "LM_STUDIO_MODEL": "test-model",
        },
    ):
        from server import create_app

        return create_app({"mode": "personal", "database": {"path": test_db_path}})


@pytest.fixture
def client(app):
    with patch.dict("os.environ", {"TRUSTED_PROXY": "127.0.0.1"}):
        test_client = app.test_client()
        test_client.environ_base["HTTP_X_FORWARDED_FOR"] = _ip()
        yield test_client


def _post(client, path, payload=None, token=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    return client.post(path, data=json.dumps(payload or {}), headers=headers)


def _login(client, display_name):
    resp = _post(client, "/api/auth/simple-login", {"display_name": display_name})
    assert resp.status_code == 200, resp.data
    return json.loads(resp.data)["token"]


def _combo_id(client, top):
    resp = _post(
        client,
        "/api/combinations",
        {
            "base": "Clear Gloss Base",
            "top": top,
            "type": "user-prediction",
            "stage": "idea",
            "prediction_grade": "unknown",
            "risk": "low",
        },
    )
    assert resp.status_code == 201, resp.data
    return json.loads(resp.data)["id"]


def _studio(client, token):
    resp = _post(client, "/api/studios", {"name": "Test Lab"}, token)
    assert resp.status_code == 201, resp.data
    return json.loads(resp.data)


def _auth(token):
    return {"Authorization": f"Bearer {token}"}


def test_anonymous_caller_gets_an_empty_queue(client):
    _combo_id(client, "Anon Combo")
    resp = client.get("/api/studios/no-such-studio/lab-queue")
    assert resp.status_code == 200
    assert json.loads(resp.data) == []


def test_member_sees_the_queue_and_claims(client):
    token = _login(client, "Member")
    combo_id = _combo_id(client, "Member Combo")
    studio = _studio(client, token)

    queue = client.get(f"/api/studios/{studio['id']}/lab-queue", headers=_auth(token))
    assert queue.status_code == 200
    assert combo_id in {row["id"] for row in json.loads(queue.data)}

    claim = _post(
        client,
        f"/api/studios/{studio['id']}/lab-queue/{combo_id}/claim",
        token=token,
    )
    assert claim.status_code == 201, claim.data
    mine = client.get(f"/api/studios/{studio['id']}/my-claims", headers=_auth(token))
    assert combo_id in {row["combination_id"] for row in json.loads(mine.data)}

    release = _post(
        client,
        f"/api/studios/{studio['id']}/lab-queue/{combo_id}/release",
        token=token,
    )
    assert release.status_code == 200, release.data


def test_outsider_sees_nothing_and_cannot_claim_or_release(client):
    member = _login(client, "Member")
    outsider = _login(client, "Outsider")
    combo_id = _combo_id(client, "Outsider Combo")
    studio = _studio(client, member)
    base = f"/api/studios/{studio['id']}"

    queue = client.get(f"{base}/lab-queue", headers=_auth(outsider))
    assert queue.status_code == 200
    assert json.loads(queue.data) == []

    claims = client.get(f"{base}/my-claims", headers=_auth(outsider))
    assert claims.status_code == 200
    assert json.loads(claims.data) == []

    claim = _post(client, f"{base}/lab-queue/{combo_id}/claim", token=outsider)
    assert claim.status_code == 403, claim.data

    assert (
        _post(
            client,
            f"{base}/lab-queue/{combo_id}/release",
            token=outsider,
        ).status_code
        == 403
    )


def test_anonymous_cannot_claim_or_release(client):
    combo_id = _combo_id(client, "Anon Combo")
    base = "/api/studios/any-studio"
    assert _post(client, f"{base}/lab-queue/{combo_id}/claim").status_code == 401
    assert _post(client, f"{base}/lab-queue/{combo_id}/release").status_code == 401


def test_only_claim_owner_or_admin_can_release_claim(client):
    admin = _login(client, "Studio Admin")
    member = _login(client, "Studio Member")
    peer = _login(client, "Studio Peer")
    studio = _studio(client, admin)
    for token in (member, peer):
        joined = _post(
            client,
            "/api/studios/join",
            {"invite_code": studio["invite_code"]},
            token=token,
        )
        assert joined.status_code == 200, joined.data

    combo_id = _combo_id(client, "Claim Owner Check")
    claim = _post(
        client,
        f"/api/studios/{studio['id']}/lab-queue/{combo_id}/claim",
        token=member,
    )
    assert claim.status_code == 201, claim.data
    release_url = f"/api/studios/{studio['id']}/lab-queue/{combo_id}/release"

    forbidden = _post(client, release_url, token=peer)
    assert forbidden.status_code == 404
    assert json.loads(forbidden.data)["error"] == "Not claimed or already released"

    owner_release = _post(client, release_url, token=member)
    assert owner_release.status_code == 200, owner_release.data

    claim = _post(
        client,
        f"/api/studios/{studio['id']}/lab-queue/{combo_id}/claim",
        token=member,
    )
    assert claim.status_code == 201, claim.data
    admin_release = _post(client, release_url, token=admin)
    assert admin_release.status_code == 200, admin_release.data


def test_studio_detail_requires_membership_to_read_invite_code(client):
    member = _login(client, "Studio Member")
    outsider = _login(client, "Other Studio Member")
    studio = _studio(client, member)
    url = f"/api/studios/{studio['id']}"

    anonymous = client.get(url)
    assert anonymous.status_code == 401

    forbidden = client.get(url, headers=_auth(outsider))
    assert forbidden.status_code == 403
    assert "invite_code" not in json.loads(forbidden.data)

    allowed = client.get(url, headers=_auth(member))
    assert allowed.status_code == 200
    assert json.loads(allowed.data)["invite_code"] == studio["invite_code"]
