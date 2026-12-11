from collections import defaultdict
from pathlib import Path
from typing import Iterable
import openpyxl
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

from automation.config.settings import EXCEL_RESULTS_DIR, ensure_output_dirs

HEADER_FILL = PatternFill(start_color="1E293B", end_color="1E293B", fill_type="solid")
HEADER_FONT = Font(color="FFFFFF", bold=True, size=11)
PASS_FILL = PatternFill(start_color="DCFCE7", end_color="DCFCE7", fill_type="solid")
FAIL_FILL = PatternFill(start_color="FEE2E2", end_color="FEE2E2", fill_type="solid")
SKIP_FILL = PatternFill(start_color="FEF9C3", end_color="FEF9C3", fill_type="solid")


def _style_sheet(ws, headers: list[str], rows: list[list]) -> None:
    ws.append(headers)
    for cell in ws[1]:
        cell.fill = HEADER_FILL
        cell.font = HEADER_FONT
        cell.alignment = Alignment(horizontal="center", vertical="center")

    for row in rows:
        ws.append(row)

    status_idx = headers.index("Status") + 1 if "Status" in headers else None
    if status_idx:
        for r in range(2, ws.max_row + 1):
            c = ws.cell(row=r, column=status_idx)
            val = str(c.value or "").upper()
            if val == "PASSED":
                c.fill = PASS_FILL
            elif val == "FAILED":
                c.fill = FAIL_FILL
            elif val in {"SKIPPED", "BLOCKED"}:
                c.fill = SKIP_FILL

    for col_idx in range(1, len(headers) + 1):
        max_len = len(str(headers[col_idx - 1]))
        for r in range(2, min(ws.max_row + 1, 250)):
            val = ws.cell(row=r, column=col_idx).value
            if val is not None:
                max_len = max(max_len, min(len(str(val)), 55))
        ws.column_dimensions[get_column_letter(col_idx)].width = max(max_len + 4, 14)
    ws.freeze_panes = "A2"


def _case_row(rec: dict) -> list:
    return [
        rec.get("test_id", ""),
        rec.get("module", ""),
        rec.get("test_name", ""),
        rec.get("status", "UNKNOWN"),
        round(float(rec.get("duration_sec", 0.0)), 4),
        rec.get("priority", "Medium"),
        rec.get("preconditions", ""),
        rec.get("steps", ""),
        rec.get("expected_result", ""),
        rec.get("actual_result", ""),
    ]


CASE_HEADERS = [
    "Test ID",
    "Module",
    "Test Name",
    "Status",
    "Execution Time",
    "Priority",
    "Preconditions",
    "Test Steps",
    "Expected Result",
    "Actual Result",
]


def _write_multi_sheet_workbook(path: Path, records: list[dict], suite_label: str) -> None:
    wb = openpyxl.Workbook()

    passed = [r for r in records if r.get("status") == "PASSED"]
    failed = [r for r in records if r.get("status") == "FAILED"]
    skipped = [r for r in records if r.get("status") in {"SKIPPED", "BLOCKED"}]

    # Sheet 1: Executed Test Cases
    ws1 = wb.active
    ws1.title = "Executed Test Cases"
    _style_sheet(ws1, CASE_HEADERS, [_case_row(r) for r in records])

    # Sheet 2: Passed Tests
    ws2 = wb.create_sheet("Passed Tests")
    _style_sheet(ws2, CASE_HEADERS, [_case_row(r) for r in passed])

    # Sheet 3: Failed Tests
    ws3 = wb.create_sheet("Failed Tests")
    fail_headers = CASE_HEADERS + ["Failure Reason", "Screenshot", "Stack Trace"]
    fail_rows = [
        _case_row(r) + [r.get("failure_reason", ""), r.get("screenshot", ""), r.get("stack_trace", "")[:500]]
        for r in failed
    ]
    _style_sheet(ws3, fail_headers, fail_rows)

    # Sheet 4: Skipped Tests
    ws4 = wb.create_sheet("Skipped Tests")
    _style_sheet(ws4, CASE_HEADERS, [_case_row(r) for r in skipped])

    # Sheet 5: Execution Metrics
    ws5 = wb.create_sheet("Execution Metrics")
    total = len(records)
    executed = len(passed) + len(failed)
    pass_rate = round((len(passed) / executed * 100.0), 2) if executed else 0.0
    total_dur = round(sum(float(r.get("duration_sec", 0.0)) for r in records), 2)

    by_mod: dict[str, dict[str, int]] = defaultdict(lambda: {"total": 0, "passed": 0, "failed": 0, "skipped": 0})
    for r in records:
        mod = r.get("module", "General")
        by_mod[mod]["total"] += 1
        st = r.get("status")
        if st == "PASSED":
            by_mod[mod]["passed"] += 1
        elif st == "FAILED":
            by_mod[mod]["failed"] += 1
        else:
            by_mod[mod]["skipped"] += 1

    metric_rows = [
        [suite_label, "Total Test Cases", total, ""],
        [suite_label, "Executed", executed, ""],
        [suite_label, "Passed", len(passed), f"{pass_rate}%"],
        [suite_label, "Failed", len(failed), ""],
        [suite_label, "Skipped / Blocked", len(skipped), ""],
        [suite_label, "Total Duration (sec)", total_dur, ""],
    ]
    for mod, stats in sorted(by_mod.items()):
        mod_exec = stats["passed"] + stats["failed"]
        mod_rate = round(stats["passed"] / mod_exec * 100.0, 2) if mod_exec else 0.0
        metric_rows.append([f"Module: {mod}", f"Passed {stats['passed']}/{stats['total']}", stats["failed"], f"{mod_rate}%"])
    _style_sheet(ws5, ["Scope", "Metric / Breakdown", "Count / Value", "Pass %"], metric_rows)

    # Sheet 6: Defect Summary
    ws6 = wb.create_sheet("Defect Summary")
    defect_rows = [
        [
            f"DEF-{idx:03d}",
            r.get("test_id", ""),
            r.get("module", ""),
            r.get("priority", "High"),
            r.get("failure_reason", "Assertion Failure")[:200],
            r.get("screenshot", ""),
        ]
        for idx, r in enumerate(failed, start=1)
    ]
    _style_sheet(
        ws6,
        ["Defect ID", "Test ID", "Module", "Severity / Priority", "Failure Summary", "Evidence Screenshot"],
        defect_rows,
    )

    wb.save(path)


def _write_single_sheet_workbook(path: Path, title: str, headers: list[str], rows: list[list]) -> None:
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = title[:31]
    _style_sheet(ws, headers, rows)
    wb.save(path)


def generate_excel_reports(records: Iterable[dict], suite_filename: str = "Automation_Test_Report.xlsx", suite_label: str = "Selenium E2E") -> dict[str, str]:
    """Generate the 6-sheet Excel report plus Passed/Failed/Summary companion workbooks."""
    ensure_output_dirs()
    record_list = list(records)
    outputs: dict[str, str] = {}

    main_path = Path(EXCEL_RESULTS_DIR) / suite_filename
    _write_multi_sheet_workbook(main_path, record_list, suite_label)
    outputs["main"] = str(main_path)

    if suite_filename == "Automation_Test_Report.xlsx":
        passed = [r for r in record_list if r.get("status") == "PASSED"]
        failed = [r for r in record_list if r.get("status") == "FAILED"]

        passed_path = Path(EXCEL_RESULTS_DIR) / "Passed_Test_Cases.xlsx"
        _write_single_sheet_workbook(passed_path, "Passed Tests", CASE_HEADERS, [_case_row(r) for r in passed])
        outputs["passed"] = str(passed_path)

        failed_path = Path(EXCEL_RESULTS_DIR) / "Failed_Test_Cases.xlsx"
        fail_headers = CASE_HEADERS + ["Failure Reason", "Screenshot", "Stack Trace"]
        fail_rows = [
            _case_row(r) + [r.get("failure_reason", ""), r.get("screenshot", ""), r.get("stack_trace", "")[:500]]
            for r in failed
        ]
        _write_single_sheet_workbook(failed_path, "Failed Tests", fail_headers, fail_rows)
        outputs["failed"] = str(failed_path)

        total = len(record_list)
        executed = len(passed) + len(failed)
        pass_pct = round(len(passed) / executed * 100.0, 2) if executed else 0.0
        summary_path = Path(EXCEL_RESULTS_DIR) / "Summary_Report.xlsx"
        summary_rows = [
            ["Suite", suite_label],
            ["Total Test Cases", total],
            ["Executed", executed],
            ["Passed", len(passed)],
            ["Failed", len(failed)],
            ["Skipped / Blocked", total - executed],
            ["Pass Percentage", f"{pass_pct}%"],
            ["Duration (s)", round(sum(float(r.get("duration_sec", 0.0)) for r in record_list), 2)],
        ]
        _write_single_sheet_workbook(summary_path, "Execution Summary", ["Metric", "Value"], summary_rows)
        outputs["summary"] = str(summary_path)

    return outputs
