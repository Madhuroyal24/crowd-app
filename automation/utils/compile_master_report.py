import json
import os
import sys
from pathlib import Path

from automation.config.settings import (
    CRITICAL_FAIL_THRESHOLD_PCT,
    JSON_RESULTS_DIR,
    PASS_THRESHOLD_PCT,
    SUMMARY_RESULTS_DIR,
    ensure_output_dirs,
)
from automation.utils.summary_publisher import publish_execution_summary


def main() -> int:
    ensure_output_dirs()
    base_url = os.environ.get("BASE_URL", "")
    build_status = os.environ.get("BUILD_STATUS", "PASS")
    deployment_status = os.environ.get("DEPLOYMENT_STATUS", "PASS")

    exec_json = Path(JSON_RESULTS_DIR) / "execution-results.json"
    selenium_records = []
    if exec_json.exists():
        data = json.loads(exec_json.read_text(encoding="utf-8"))
        selenium_records = data.get("results", [])

    suite_summaries = {}
    for sfile in sorted(Path(JSON_RESULTS_DIR).glob("*-results.json")):
        if sfile.name == "execution-results.json":
            continue
        try:
            suite_summaries[sfile.stem.replace("-results", "")] = json.loads(
                sfile.read_text(encoding="utf-8")
            )
        except Exception:
            pass

    summary = publish_execution_summary(
        selenium_records,
        base_url=base_url or "https://github.io/",
        build_status=build_status,
        deployment_status=deployment_status,
        suite_summaries=suite_summaries,
    )

    if suite_summaries:
        extra = ["\n### Multi-Suite Excel Reports Generated"]
        for key, info in suite_summaries.items():
            extra.append(
                f"- **{info.get('suite', key)}**: `{info.get('excel')}` "
                f"(Total: {info.get('total')}, Passed: {info.get('passed')}, "
                f"Failed: {info.get('failed')}, Skipped: {info.get('skipped')})"
            )
        extra_md = "\n".join(extra) + "\n"
        sum_file = Path(SUMMARY_RESULTS_DIR) / "summary.md"
        sum_file.write_text(sum_file.read_text(encoding="utf-8") + extra_md, encoding="utf-8")
        gh_sum = os.environ.get("GITHUB_STEP_SUMMARY")
        if gh_sum:
            with open(gh_sum, "a", encoding="utf-8") as fh:
                fh.write(extra_md)

    if not summary.get("gatePassed"):
        print(
            f"Quality Gate FAILED: deployment={deployment_status}, "
            f"pass={summary['passPercentage']}% (min {PASS_THRESHOLD_PCT}%), "
            f"critical_fail={summary['criticalFailPercentage']}% (max {CRITICAL_FAIL_THRESHOLD_PCT}%)"
        )
        return 1

    print(f"Quality Gate PASSED: {summary['passPercentage']}% pass rate.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
