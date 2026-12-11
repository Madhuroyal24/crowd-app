import json
import os
import traceback
from pathlib import Path
import pytest

from automation.config.settings import (
    JSON_RESULTS_DIR,
    ensure_output_dirs,
    validate_live_base_url,
)
from automation.drivers.driver_factory import create_chrome_driver
from automation.utils.excel_reporter import generate_excel_reports
from automation.utils.html_reporter import generate_html_reports
from automation.utils.logger import get_logger
from automation.utils.screenshot import capture_screenshot
from automation.utils.summary_publisher import publish_execution_summary

logger = get_logger("crowdpulse.pytest")

SUITE_EXCEL_MAP = {
    "selenium": ("Automation_Test_Report.xlsx", "Selenium — Website Tests"),
    "appium": ("Appium_Test_Report.xlsx", "Appium — Android Tests"),
    "unit": ("Unit_Test_Report.xlsx", "Unit Tests — API"),
    "validation": ("Validation_Test_Report.xlsx", "Validation Tests"),
    "load": ("Load_Test_Report.xlsx", "Load Testing — Performance"),
    "deployment": ("Deployment_Test_Report.xlsx", "Deployment Status"),
}


def pytest_addoption(parser):
    parser.addoption(
        "--suite-name",
        action="store",
        default=os.environ.get("TEST_SUITE_NAME", "selenium"),
        help="Suite name for report output naming",
    )


def _worker_records_file(config) -> Path:
    ensure_output_dirs()
    worker_id = os.environ.get("PYTEST_XDIST_WORKER", "master")
    suite = config.getoption("--suite-name")
    return Path(JSON_RESULTS_DIR) / f".records_{suite}_{worker_id}.jsonl"


@pytest.fixture(scope="session")
def live_base_url() -> str:
    return validate_live_base_url()


@pytest.fixture(scope="session")
def chrome_driver(live_base_url):
    driver = create_chrome_driver()
    yield driver
    try:
        driver.quit()
    except Exception:
        pass


@pytest.fixture
def case_meta(request):
    """Attach structured test metadata for reporting on pass/fail/skip."""
    meta = {
        "test_id": request.node.name,
        "module": "General",
        "test_name": request.node.name,
        "priority": "Medium",
        "preconditions": "",
        "steps": "",
        "expected_result": "",
        "actual_result": "",
        "screenshot": "",
        "console_logs": [],
    }
    request.node._cp_meta = meta
    return meta


@pytest.hookimpl(hookwrapper=True)
def pytest_runtest_makereport(item, call):
    outcome = yield
    report = outcome.get_result()

    if report.when == "call" or (report.when == "setup" and report.skipped):
        meta = getattr(item, "_cp_meta", None) or {}
        spec = item.callspec.params.get("spec") if hasattr(item, "callspec") else None

        test_id = getattr(spec, "test_id", None) or meta.get("test_id") or item.name
        module = getattr(spec, "module", None) or meta.get("module") or "General"
        test_name = getattr(spec, "test_name", None) or meta.get("test_name") or item.name
        priority = getattr(spec, "priority", None) or meta.get("priority") or "Medium"
        preconditions = getattr(spec, "preconditions", None) or meta.get("preconditions") or ""
        steps = getattr(spec, "steps", None) or meta.get("steps") or ""
        expected_result = getattr(spec, "expected_result", None) or meta.get("expected_result") or ""

        status = "PASSED" if report.passed else ("SKIPPED" if report.skipped else "FAILED")
        failure_reason = ""
        stack_trace = ""
        screenshot_path = meta.get("screenshot", "")
        console_logs = meta.get("console_logs", [])

        if report.failed:
            failure_reason = str(call.excinfo.value) if call.excinfo else "Test assertion failed"
            stack_trace = "".join(traceback.format_exception(call.excinfo.type, call.excinfo.value, call.excinfo.tb)) if call.excinfo else ""
            driver = item.funcargs.get("chrome_driver")
            if driver is not None:
                screenshot_path = capture_screenshot(driver, test_id, suffix="fail") or ""
                try:
                    console_logs = [
                        e.get("message", "")
                        for e in driver.get_log("browser")
                        if e.get("level") in {"SEVERE", "WARNING"}
                    ][:10]
                except Exception:
                    pass

        rec = {
            "test_id": test_id,
            "module": module,
            "test_name": test_name,
            "status": status,
            "duration_sec": round(float(report.duration), 4),
            "priority": priority,
            "preconditions": preconditions,
            "steps": steps,
            "expected_result": expected_result,
            "actual_result": meta.get("actual_result") or ("Passed as expected" if status == "PASSED" else failure_reason),
            "failure_reason": failure_reason,
            "stack_trace": stack_trace,
            "screenshot": screenshot_path,
            "console_logs": console_logs,
        }

        rec_file = _worker_records_file(item.config)
        with open(rec_file, "a", encoding="utf-8") as fh:
            fh.write(json.dumps(rec, ensure_ascii=False) + "\n")


def pytest_sessionstart(session):
    ensure_output_dirs()
    suite = session.config.getoption("--suite-name")
    if not hasattr(session.config, "workerinput"):
        # Master removes stale worker jsonl files for this suite
        for p in Path(JSON_RESULTS_DIR).glob(f".records_{suite}_*.jsonl"):
            p.unlink(missing_ok=True)


def pytest_sessionfinish(session, exitstatus):
    if hasattr(session.config, "workerinput"):
        return

    suite = session.config.getoption("--suite-name")
    records: list[dict] = []
    for p in sorted(Path(JSON_RESULTS_DIR).glob(f".records_{suite}_*.jsonl")):
        for line in p.read_text(encoding="utf-8").splitlines():
            if line.strip():
                records.append(json.loads(line))
        p.unlink(missing_ok=True)

    if not records:
        return

    excel_filename, suite_label = SUITE_EXCEL_MAP.get(
        suite, (f"{suite.title()}_Test_Report.xlsx", suite.title())
    )
    generate_excel_reports(records, suite_filename=excel_filename, suite_label=suite_label)

    target_url = os.environ.get("BASE_URL", "local-suite")
    if suite == "selenium":
        generate_html_reports(records, base_url=target_url)
        publish_execution_summary(records, base_url=target_url)
    else:
        summary_file = Path(JSON_RESULTS_DIR) / f"{suite}-results.json"
        passed = sum(1 for r in records if r["status"] == "PASSED")
        failed = sum(1 for r in records if r["status"] == "FAILED")
        skipped = len(records) - passed - failed
        summary_file.write_text(
            json.dumps(
                {
                    "suite": suite_label,
                    "excel": excel_filename,
                    "total": len(records),
                    "passed": passed,
                    "failed": failed,
                    "skipped": skipped,
                    "durationSec": round(sum(r["duration_sec"] for r in records), 2),
                },
                indent=2,
            ),
            encoding="utf-8",
        )
