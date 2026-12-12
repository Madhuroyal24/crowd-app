from urllib.parse import urljoin
import pytest
import requests

from automation.config.settings import validate_live_base_url
from automation.data.test_data import TestCaseSpec, _make_cases


def _build_deploy_cases() -> list[TestCaseSpec]:
    scenarios = [
        ("Live root BASE_URL returns HTTP 200", "GitHub Pages deployed", "GET BASE_URL", "Status 200 & non-empty HTML", "dep_root", {}),
        ("CSS asset styles.css loads over HTTPS", "GitHub Pages deployed", "GET styles.css", "Status 200 & CSS selectors present", "dep_css", {}),
        ("JS bundle app.js loads over HTTPS", "GitHub Pages deployed", "GET app.js", "Status 200 & JS functions present", "dep_js", {}),
        ("Firebase config firebase-config.js loads", "GitHub Pages deployed", "GET firebase-config.js", "Status 200 & FIREBASE_CONFIG present", "dep_firebase", {}),
        ("PWA manifest.json loads with CrowdPulse metadata", "GitHub Pages deployed", "GET manifest.json", "Valid JSON with CrowdPulse name", "dep_manifest", {}),
        ("Service worker sw.js deployed", "GitHub Pages deployed", "GET sw.js", "Status 200", "dep_sw", {}),
    ]
    return _make_cases("DEP", "Deployment Status", 300, ["Critical", "High"], scenarios)


DEPLOY_CASES = _build_deploy_cases()


_SESSION = requests.Session()


@pytest.mark.parametrize("spec", DEPLOY_CASES, ids=[c.test_id for c in DEPLOY_CASES])
def test_live_deployment_status(spec: TestCaseSpec, case_meta):
    base_url = validate_live_base_url()
    a = spec.action

    if a == "dep_root":
        r = _SESSION.get(base_url, timeout=15)
        assert r.status_code == 200 and 'id="page-home"' in r.text
    elif a == "dep_css":
        r = _SESSION.get(urljoin(base_url, "styles.css"), timeout=15)
        assert r.status_code == 200 and ".hero-title" in r.text
    elif a == "dep_js":
        r = _SESSION.get(urljoin(base_url, "app.js"), timeout=15)
        assert r.status_code == 200 and "navigateTo" in r.text
    elif a == "dep_firebase":
        r = _SESSION.get(urljoin(base_url, "firebase-config.js"), timeout=15)
        assert r.status_code == 200 and "FIREBASE_CONFIG" in r.text
    elif a == "dep_manifest":
        r = _SESSION.get(urljoin(base_url, "manifest.json"), timeout=15)
        assert r.status_code == 200 and "CrowdPulse" in r.text
    elif a == "dep_sw":
        r = _SESSION.get(urljoin(base_url, "sw.js"), timeout=15)
        assert r.status_code == 200
    case_meta["actual_result"] = f"Verified {a} on {base_url}"
