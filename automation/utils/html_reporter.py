from collections import defaultdict
from datetime import datetime, timezone
from html import escape
from pathlib import Path
from typing import Iterable

from automation.config.settings import HTML_RESULTS_DIR, ensure_output_dirs


def generate_html_reports(records: Iterable[dict], base_url: str, title: str = "CrowdPulse Live E2E Execution Report") -> dict[str, str]:
    """Generate execution-report.html and dashboard.html with KPIs, failures, screenshots, and module bars."""
    ensure_output_dirs()
    recs = list(records)
    total = len(recs)
    passed = [r for r in recs if r.get("status") == "PASSED"]
    failed = [r for r in recs if r.get("status") == "FAILED"]
    skipped = [r for r in recs if r.get("status") in {"SKIPPED", "BLOCKED"}]
    executed = len(passed) + len(failed)
    pass_rate = round((len(passed) / executed * 100.0), 2) if executed else 0.0
    duration = round(sum(float(r.get("duration_sec", 0.0)) for r in recs), 2)
    stamp = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")

    by_mod: dict[str, dict[str, int]] = defaultdict(lambda: {"passed": 0, "failed": 0, "skipped": 0, "total": 0})
    for r in recs:
        m = r.get("module", "General")
        by_mod[m]["total"] += 1
        st = r.get("status")
        if st == "PASSED":
            by_mod[m]["passed"] += 1
        elif st == "FAILED":
            by_mod[m]["failed"] += 1
        else:
            by_mod[m]["skipped"] += 1

    module_bars = []
    for mod, s in sorted(by_mod.items()):
        ex = s["passed"] + s["failed"]
        pct = round(s["passed"] / ex * 100.0, 1) if ex else 0.0
        module_bars.append(
            f'<div class="bar-row"><span class="bar-lbl">{escape(mod)} ({s["passed"]}/{s["total"]})</span>'
            f'<div class="bar-track"><div class="bar-fill" style="width:{pct}%"></div></div>'
            f'<span class="bar-val">{pct}%</span></div>'
        )

    failure_rows = []
    for r in failed:
        shot = r.get("screenshot") or ""
        shot_html = f'<a href="../Screenshots/{escape(Path(shot).name)}">{escape(Path(shot).name)}</a>' if shot else "N/A"
        failure_rows.append(
            f"<tr><td>{escape(r.get('test_id',''))}</td><td>{escape(r.get('module',''))}</td>"
            f"<td>{escape(r.get('test_name',''))}</td><td>{escape(r.get('failure_reason','')[:180])}</td>"
            f"<td>{shot_html}</td></tr>"
        )

    case_rows = []
    for r in recs:
        st = r.get("status", "UNKNOWN")
        cls = "pass" if st == "PASSED" else ("fail" if st == "FAILED" else "skip")
        case_rows.append(
            f"<tr><td>{escape(r.get('test_id',''))}</td><td>{escape(r.get('module',''))}</td>"
            f"<td>{escape(r.get('test_name',''))}</td><td><span class='pill {cls}'>{escape(st)}</span></td>"
            f"<td>{r.get('duration_sec',0):.3f}s</td><td>{escape(r.get('priority','Medium'))}</td></tr>"
        )

    style = """
    body{font-family:Inter,system-ui,sans-serif;background:#060c18;color:#e2e8f0;margin:0;padding:28px;}
    .wrap{max-width:1220px;margin:0 auto;}
    h1,h2{color:#fff;margin:0 0 12px;}
    .meta{color:#94a3b8;font-size:13px;margin-bottom:24px;}
    .grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:14px;margin-bottom:24px;}
    .card{background:#0d1829;border:1px solid #1e293b;border-radius:14px;padding:16px;}
    .kpi{font-size:28px;font-weight:800;margin-top:6px;}
    .pass{color:#10b981;} .fail{color:#ef4444;} .skip{color:#f59e0b;} .blue{color:#3b82f6;}
    .pill{padding:3px 10px;border-radius:999px;font-size:11px;font-weight:700;background:#1e293b;}
    .pill.pass{background:rgba(16,185,129,.15);color:#34d399;}
    .pill.fail{background:rgba(239,68,68,.15);color:#f87171;}
    .pill.skip{background:rgba(245,158,11,.15);color:#fbbf24;}
    table{width:100%;border-collapse:collapse;background:#0d1829;border:1px solid #1e293b;border-radius:12px;overflow:hidden;margin-bottom:24px;}
    th,td{padding:10px 12px;border-bottom:1px solid #1e293b;text-align:left;font-size:12.5px;}
    th{background:#122036;color:#93c5fd;}
    .bar-row{display:flex;align-items:center;gap:12px;margin:8px 0;}
    .bar-lbl{width:240px;font-size:12.5px;color:#cbd5e1;}
    .bar-track{flex:1;height:10px;background:#1e293b;border-radius:999px;overflow:hidden;}
    .bar-fill{height:100%;background:linear-gradient(90deg,#3b82f6,#10b981);}
    .bar-val{width:54px;text-align:right;font-size:12px;font-weight:700;}
    a{color:#60a5fa;}
    """

    kpis_html = f"""
    <div class="grid">
      <div class="card"><div>Total Tests</div><div class="kpi blue">{total}</div></div>
      <div class="card"><div>Passed</div><div class="kpi pass">{len(passed)}</div></div>
      <div class="card"><div>Failed</div><div class="kpi fail">{len(failed)}</div></div>
      <div class="card"><div>Skipped / Blocked</div><div class="kpi skip">{len(skipped)}</div></div>
      <div class="card"><div>Success Rate</div><div class="kpi pass">{pass_rate}%</div></div>
      <div class="card"><div>Duration</div><div class="kpi blue">{duration}s</div></div>
    </div>
    """

    exec_html = f"""<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>{escape(title)}</title>
    <style>{style}</style></head><body><div class="wrap">
    <h1>{escape(title)}</h1>
    <div class="meta">Target URL: <code>{escape(base_url)}</code> &bull; Executed: {stamp}</div>
    {kpis_html}
    <div class="card" style="margin-bottom:24px;"><h2>Module Pass Rate Breakdown</h2>{''.join(module_bars)}</div>
    <h2>Failure Details ({len(failed)})</h2>
    <table><thead><tr><th>Test ID</th><th>Module</th><th>Test Name</th><th>Failure Reason</th><th>Screenshot</th></tr></thead>
    <tbody>{''.join(failure_rows) or '<tr><td colspan="5">Zero failures recorded.</td></tr>'}</tbody></table>
    <h2>All Executed Test Cases ({total})</h2>
    <table><thead><tr><th>Test ID</th><th>Module</th><th>Test Name</th><th>Status</th><th>Duration</th><th>Priority</th></tr></thead>
    <tbody>{''.join(case_rows)}</tbody></table>
    </div></body></html>"""

    dash_html = f"""<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>CrowdPulse QA Dashboard</title>
    <style>{style}</style></head><body><div class="wrap">
    <h1>CrowdPulse CI/CD QA Dashboard</h1>
    <div class="meta">Live Deployment: <code>{escape(base_url)}</code> &bull; Updated: {stamp}</div>
    {kpis_html}
    <div class="card" style="margin-bottom:24px;"><h2>Pass Trend by Module</h2>{''.join(module_bars)}</div>
    <div class="card"><h2>Top Failed Cases</h2>
    <table><thead><tr><th>Test ID</th><th>Module</th><th>Test Name</th><th>Reason</th><th>Screenshot</th></tr></thead>
    <tbody>{''.join(failure_rows[:25]) or '<tr><td colspan="5">All executed tests passed cleanly.</td></tr>'}</tbody></table>
    </div></div></body></html>"""

    exec_path = Path(HTML_RESULTS_DIR) / "execution-report.html"
    dash_path = Path(HTML_RESULTS_DIR) / "dashboard.html"
    exec_path.write_text(exec_html, encoding="utf-8")
    dash_path.write_text(dash_html, encoding="utf-8")
    return {"execution": str(exec_path), "dashboard": str(dash_path)}
