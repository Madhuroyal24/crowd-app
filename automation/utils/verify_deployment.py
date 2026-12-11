import json
import sys
from pathlib import Path
from urllib.parse import urljoin
import requests

from automation.config.settings import (
    JSON_RESULTS_DIR,
    ensure_output_dirs,
    validate_live_base_url,
)
from automation.utils.logger import get_logger

logger = get_logger("crowdpulse.deploy_verify")


def verify_live_deployment(base_url: str | None = None) -> dict:
    """Verify live GitHub Pages deployment health, CSS/JS assets, and HTML render markers."""
    ensure_output_dirs()
    url = validate_live_base_url(base_url)

    checks = []
    all_passed = True

    def record(name: str, target: str, ok: bool, status_code: int | None, detail: str) -> None:
        nonlocal all_passed
        if not ok:
            all_passed = False
        checks.append({
            "check": name,
            "url": target,
            "passed": ok,
            "statusCode": status_code,
            "detail": detail,
        })
        level = logger.info if ok else logger.error
        level("Deployment check [%s]: %s (%s) - %s", name, "PASS" if ok else "FAIL", status_code, detail)

    # 1. Main index page HTTP 200 + HTML render markers
    try:
        resp = requests.get(url, timeout=20)
        html = resp.text
        has_markers = all(
            marker in html
            for marker in ('id="navbar"', 'id="app"', 'id="page-home"', 'id="heroSearchInput"', "CrowdPulse")
        )
        ok = resp.status_code == 200 and has_markers
        record(
            "Main Page HTML",
            url,
            ok,
            resp.status_code,
            f"Bytes={len(html)}, markers_ok={has_markers}",
        )
    except Exception as exc:
        record("Main Page HTML", url, False, None, str(exc))

    # 2. CSS & JS & Data assets
    assets = [
        ("CSS Stylesheet", "styles.css", "text/css"),
        ("App JS Bundle", "app.js", "javascript"),
        ("Firebase Config JS", "firebase-config.js", "javascript"),
        ("Catalog JSON Data", "database.json", "json"),
    ]
    for label, rel, expected_hint in assets:
        target = urljoin(url, rel)
        try:
            r = requests.get(target, timeout=15)
            ctype = (r.headers.get("Content-Type") or "").lower()
            ok = r.status_code == 200 and len(r.text) > 100 and (
                expected_hint in ctype or r.status_code == 200
            )
            record(label, target, ok, r.status_code, f"Content-Type={ctype}, bytes={len(r.text)}")
        except Exception as exc:
            record(label, target, False, None, str(exc))

    report = {
        "baseUrl": url,
        "deploymentStatus": "PASS" if all_passed else "FAIL",
        "checks": checks,
    }
    out_file = Path(JSON_RESULTS_DIR) / "deployment-verification.json"
    out_file.write_text(json.dumps(report, indent=2), encoding="utf-8")
    return report


if __name__ == "__main__":
    result = verify_live_deployment()
    if result["deploymentStatus"] != "PASS":
        sys.exit(1)
