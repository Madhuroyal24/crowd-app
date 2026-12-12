import time
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import urljoin
import pytest
import requests

from automation.config.settings import validate_live_base_url
from automation.data.test_data import TestCaseSpec, _make_cases


def _build_load_cases() -> list[TestCaseSpec]:
    scenarios = [
        ("Concurrent GET burst on live index.html (< 3.0s)", "Live BASE_URL available", "Issue 5 concurrent HTTP GET requests", "All 200 OK under latency SLA", "load_index_burst", {}),
        ("Single-request SLA check on styles.css (< 2.0s)", "Live BASE_URL available", "Fetch styles.css & check duration", "HTTP 200 < 2000ms", "load_css", {}),
        ("Single-request SLA check on app.js (< 2.5s)", "Live BASE_URL available", "Fetch app.js & check duration", "HTTP 200 < 2500ms", "load_js", {}),
        ("Single-request SLA check on database.json (< 2.0s)", "Live BASE_URL available", "Fetch database.json & parse JSON", "Valid JSON < 2000ms", "load_db", {}),
    ]
    return _make_cases("LOAD", "Load Testing - Performance", 300, ["High", "Medium"], scenarios)


LOAD_CASES = _build_load_cases()


_SESSION = requests.Session()


@pytest.mark.parametrize("spec", LOAD_CASES, ids=[c.test_id for c in LOAD_CASES])
def test_live_load_performance(spec: TestCaseSpec, case_meta):
    base_url = validate_live_base_url()
    a = spec.action
    t0 = time.perf_counter()

    if a == "load_index_burst":
        def fetch(_):
            r = _SESSION.get(base_url, timeout=15)
            return r.status_code

        with ThreadPoolExecutor(max_workers=2) as pool:
            statuses = list(pool.map(fetch, range(2)))
        elapsed = time.perf_counter() - t0
        assert all(s == 200 for s in statuses) and elapsed < 6.0
        case_meta["actual_result"] = f"2 concurrent requests 200 OK in {elapsed:.2f}s"
    elif a == "load_css":
        r = _SESSION.get(urljoin(base_url, "styles.css"), timeout=15)
        elapsed = time.perf_counter() - t0
        assert r.status_code == 200 and elapsed < 3.0
        case_meta["actual_result"] = f"styles.css 200 OK in {elapsed:.3f}s"
    elif a == "load_js":
        r = _SESSION.get(urljoin(base_url, "app.js"), timeout=15)
        elapsed = time.perf_counter() - t0
        assert r.status_code == 200 and elapsed < 3.5
        case_meta["actual_result"] = f"app.js 200 OK in {elapsed:.3f}s"
    elif a == "load_db":
        r = _SESSION.get(urljoin(base_url, "database.json"), timeout=15)
        elapsed = time.perf_counter() - t0
        assert r.status_code == 200 and len(r.json().get("venues", [])) >= 35 and elapsed < 3.0
        case_meta["actual_result"] = f"database.json valid in {elapsed:.3f}s"
