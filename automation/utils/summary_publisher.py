import json
import os
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path
from typing import Iterable

from automation.config.settings import (
    CRITICAL_FAIL_THRESHOLD_PCT,
    JSON_RESULTS_DIR,
    PASS_THRESHOLD_PCT,
    SUMMARY_RESULTS_DIR,
    ensure_output_dirs,
)


def publish_execution_summary(
    records: Iterable[dict],
    base_url: str,
    build_status: str = "PASS",
    deployment_status: str = "PASS",
    suite_summaries: dict | None = None,
) -> dict:
    """Write execution-results.json, summary.md, and GitHub Actions Step Summary."""
    ensure_output_dirs()
    recs = list(records)
    total = len(recs)
    passed = [r for r in recs if r.get("status") == "PASSED"]
    failed = [r for r in recs if r.get("status") == "FAILED"]
    skipped = [r for r in recs if r.get("status") in {"SKIPPED", "BLOCKED"}]
    executed = len(passed) + len(failed)
    pass_pct = round(len(passed) / executed * 100.0, 2) if executed else 0.0
    duration = round(sum(float(r.get("duration_sec", 0.0)) for r in recs), 2)

    critical_cases = [r for r in recs if str(r.get("priority", "")).lower() in {"critical", "high"}]
    critical_failed = [r for r in critical_cases if r.get("status") == "FAILED"]
    critical_fail_pct = round(len(critical_failed) / len(critical_cases) * 100.0, 2) if critical_cases else 0.0

    by_mod: dict[str, dict[str, int]] = defaultdict(lambda: {"passed": 0, "failed": 0, "total": 0})
    for r in recs:
        mod = r.get("module", "General")
        by_mod[mod]["total"] += 1
        if r.get("status") == "PASSED":
            by_mod[mod]["passed"] += 1
        elif r.get("status") == "FAILED":
            by_mod[mod]["failed"] += 1

    module_rates = []
    for mod, st in by_mod.items():
        ex = st["passed"] + st["failed"]
        rate = round(st["passed"] / ex * 100.0, 2) if ex else 0.0
        module_rates.append({"module": mod, "passRate": rate, "failed": st["failed"], "total": st["total"]})

    top_failed_mods = sorted([m for m in module_rates if m["failed"] > 0], key=lambda x: x["failed"], reverse=True)[:5]
    top_passing_mods = sorted(module_rates, key=lambda x: x["passRate"], reverse=True)[:5]

    gate_passed = (
        deployment_status == "PASS"
        and pass_pct >= PASS_THRESHOLD_PCT
        and critical_fail_pct <= CRITICAL_FAIL_THRESHOLD_PCT
    )

    stamp = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")

    payload = {
        "deploymentUrl": base_url,
        "executionDate": stamp,
        "buildStatus": build_status,
        "deploymentStatus": deployment_status,
        "totalTestCases": total,
        "executed": executed,
        "passed": len(passed),
        "failed": len(failed),
        "skipped": len(skipped),
        "passPercentage": pass_pct,
        "criticalFailPercentage": critical_fail_pct,
        "executionDurationSec": duration,
        "gatePassed": gate_passed,
        "topFailedModules": top_failed_mods,
        "topPassingModules": top_passing_mods,
        "suiteSummaries": suite_summaries or {},
        "results": recs,
    }
    json_path = Path(JSON_RESULTS_DIR) / "execution-results.json"
    json_path.write_text(json.dumps(payload, indent=2), encoding="utf-8")

    failed_lines = "\n".join(
        f"- `{r.get('test_id')}` | **{r.get('test_name')}** — {r.get('failure_reason')}"
        for r in failed[:15]
    ) or "- None"

    failed_mod_lines = "\n".join(
        f"- **{m['module']}**: {m['failed']} failed ({m['passRate']}% pass)"
        for m in top_failed_mods
    ) or "- None"

    passing_mod_lines = "\n".join(
        f"- **{m['module']}**: {m['passRate']}%"
        for m in top_passing_mods
    ) or "- None"

    md = f"""# Live GitHub Pages E2E Execution Summary

**Deployment URL:** {base_url}
**Execution Date:** {stamp}
**Build Status:** {build_status}
**Deployment Status:** {deployment_status}
**Quality Gate:** {"PASS" if gate_passed else "FAIL"} (Pass >= {PASS_THRESHOLD_PCT}%, Critical Fail <= {CRITICAL_FAIL_THRESHOLD_PCT}%)

| Metric | Value |
| :--- | :--- |
| **Total Test Cases** | {total} |
| **Executed** | {executed} |
| **Passed** | {len(passed)} |
| **Failed** | {len(failed)} |
| **Skipped** | {len(skipped)} |
| **Pass Percentage** | {pass_pct}% |
| **Execution Duration** | {duration}s |

### Top Failed Modules
{failed_mod_lines}

### Failed Tests
{failed_lines}

### Top Passing Modules
{passing_mod_lines}

### Artifacts Generated
- ✓ Excel Reports (`Automation_Test_Report.xlsx`, `Failed_Test_Cases.xlsx`, `Passed_Test_Cases.xlsx`, `Summary_Report.xlsx`)
- ✓ HTML Reports (`execution-report.html`, `dashboard.html`)
- ✓ Screenshots (`Test Results/Screenshots/`)
- ✓ Logs (`Test Results/Logs/`)
- ✓ JSON Results (`execution-results.json`)
"""
    summary_path = Path(SUMMARY_RESULTS_DIR) / "summary.md"
    summary_path.write_text(md, encoding="utf-8")

    gh_summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if gh_summary:
        with open(gh_summary, "a", encoding="utf-8") as fh:
            fh.write(md + "\n")

    return payload
