"""Generate and verify the public association; never read private key material."""
import hashlib
import json
import re
import sys
import urllib.request
from pathlib import Path

PACKAGE = "win.cheems.runtimepreview.debug"
RELATION = "delegate_permission/common.handle_all_urls"


def statement(cert):
    digest = hashlib.sha256(cert).hexdigest().upper()
    fingerprint = ":".join(digest[i:i+2] for i in range(0, len(digest), 2))
    return [{"relation": [RELATION], "target": {
        "namespace": "android_app", "package_name": PACKAGE,
        "sha256_cert_fingerprints": [fingerprint]}}]


def matches(document, expected):
    if not isinstance(document, list):
        return False
    for entry in document:
        if not isinstance(entry, dict):
            continue
        target = entry.get("target")
        relations = entry.get("relation")
        if not isinstance(target, dict) or not isinstance(relations, list):
            continue
        fingerprints = target.get("sha256_cert_fingerprints")
        if (RELATION in relations and target.get("namespace") == "android_app"
                and target.get("package_name") == PACKAGE
                and isinstance(fingerprints, list)
                and expected in fingerprints):
            return True
    return False


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def check(path, host):
    if not re.fullmatch(r"(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,63}", host):
        raise ValueError("Invalid registered HTTPS host")
    expected = json.loads(Path(path).read_text())[0]["target"]["sha256_cert_fingerprints"][0]
    url = "https://" + host + "/.well-known/assetlinks.json"
    opener = urllib.request.build_opener(NoRedirect())
    request = urllib.request.Request(url, headers={"Accept": "application/json"})
    with opener.open(request, timeout=20) as response:
        if response.status != 200 or response.headers.get_content_type() != "application/json":
            raise ValueError("Association must be HTTP 200 application/json")
        body = response.read(262145)
    if len(body) > 262144 or not matches(json.loads(body), expected):
        raise ValueError("Published association does not match the candidate signing certificate")
    print("Public HTTPS association matches candidate signing certificate")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit("Usage: verify_app_links.py prepare CERT.der OUT.json | check EXPECTED.json HOST")
    mode, first, second = sys.argv[1:]
    if mode == "prepare":
        cert = Path(first).read_bytes()
        if not cert:
            raise SystemExit("Missing public certificate")
        Path(second).write_text(json.dumps(statement(cert), indent=2) + "\n")
    elif mode == "check":
        check(first, second)
    else:
        raise SystemExit("Unknown mode")
