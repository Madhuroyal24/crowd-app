import os
from pathlib import Path
from urllib.parse import urlparse

PROJECT_ROOT = Path(__file__).resolve().parents[2]
AUTOMATION_ROOT = PROJECT_ROOT / "automation"
REPORTS_DIR = AUTOMATION_ROOT / "reports"
SCREENSHOTS_DIR = AUTOMATION_ROOT / "screenshots"
LOGS_DIR = AUTOMATION_ROOT / "logs"

TEST_RESULTS_ROOT = PROJECT_ROOT / "Test Results"
EXCEL_RESULTS_DIR = TEST_RESULTS_ROOT / "Excel"
HTML_RESULTS_DIR = TEST_RESULTS_ROOT / "HTML"
SCREENSHOT_RESULTS_DIR = TEST_RESULTS_ROOT / "Screenshots"
LOG_RESULTS_DIR = TEST_RESULTS_ROOT / "Logs"
JSON_RESULTS_DIR = TEST_RESULTS_ROOT / "JSON"
SUMMARY_RESULTS_DIR = TEST_RESULTS_ROOT / "Summary"

FORBIDDEN_LOCAL_HOSTS = {"localhost", "127.0.0.1", "0.0.0.0", "::1"}

DEFAULT_TIMEOUT = int(os.environ.get("SELENIUM_TIMEOUT", "15"))
RETRY_ATTEMPTS = int(os.environ.get("TEST_RETRY_ATTEMPTS", "2"))
HEADLESS = os.environ.get("HEADLESS", "true").lower() != "false"
PASS_THRESHOLD_PCT = float(os.environ.get("PASS_THRESHOLD_PCT", "95.0"))
CRITICAL_FAIL_THRESHOLD_PCT = float(os.environ.get("CRITICAL_FAIL_THRESHOLD_PCT", "5.0"))


def ensure_output_dirs() -> None:
    """Create all automation and Test Results output folders if missing."""
    for d in (
        REPORTS_DIR,
        SCREENSHOTS_DIR,
        LOGS_DIR,
        EXCEL_RESULTS_DIR,
        HTML_RESULTS_DIR,
        SCREENSHOT_RESULTS_DIR,
        LOG_RESULTS_DIR,
        JSON_RESULTS_DIR,
        SUMMARY_RESULTS_DIR,
    ):
        d.mkdir(parents=True, exist_ok=True)


def validate_live_base_url(raw_url: str | None = None) -> str:
    """
    Validate and normalize BASE_URL.
    Strictly forbids localhost, 127.0.0.1, or local dev servers so Selenium
    only executes against the live deployed GitHub Pages URL.
    """
    url = (raw_url if raw_url is not None else os.environ.get("BASE_URL", "")).strip()
    if not url:
        raise EnvironmentError(
            "BASE_URL environment variable is required (e.g. BASE_URL=https://<username>.github.io/<repo>/). "
            "Hardcoded or local development URLs are forbidden."
        )

    parsed = urlparse(url)
    if parsed.scheme not in {"http", "https"} or not parsed.netloc:
        raise ValueError(f"Invalid BASE_URL '{url}': must be an http/https URL.")

    hostname = (parsed.hostname or "").lower()
    if hostname in FORBIDDEN_LOCAL_HOSTS or hostname.endswith(".local"):
        raise ValueError(
            f"Forbidden BASE_URL '{url}': Selenium must never run against localhost or local servers."
        )

    if not url.endswith("/"):
        url += "/"
    return url


def get_base_url_or_placeholder() -> str:
    """Return validated BASE_URL when configured, or raise if invoked for live runs."""
    return validate_live_base_url()
