"""Check remote subresource integrity pins against the named assets."""

import base64
import hashlib
from html.parser import HTMLParser
from pathlib import Path
from urllib.request import Request, urlopen


class IntegrityAssets(HTMLParser):
    def __init__(self):
        super().__init__()
        self.assets = []

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        integrity = attributes.get("integrity")
        url = attributes.get("src") or attributes.get("href")
        if integrity and url:
            self.assets.append((tag, url, integrity))


def test_frontend_integrity_hashes_match_remote_assets():
    html = (Path(__file__).parents[1] / "frontend" / "index.html").read_text(
        encoding="utf-8"
    )
    parser = IntegrityAssets()
    parser.feed(html)
    assert parser.assets, "frontend/index.html has no integrity-protected assets"

    for tag, url, integrity in parser.assets:
        with urlopen(
            Request(url, headers={"User-Agent": "openglaze-ci-integrity-check"}),
            timeout=30,
        ) as response:
            asset = response.read()
        valid = False
        for pin in integrity.split():
            algorithm, separator, expected = pin.partition("-")
            if not separator or algorithm not in {"sha256", "sha384", "sha512"}:
                continue
            actual = base64.b64encode(hashlib.new(algorithm, asset).digest()).decode(
                "ascii"
            )
            valid |= actual == expected
        assert valid, f"{tag} integrity mismatch for {url}"
