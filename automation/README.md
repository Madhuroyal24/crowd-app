# CrowdPulse Phase 7 — Live CI/CD & E2E Automation Framework

## 1. Folder Structure

```text
automation/
├── config/
│   └── settings.py           # Strict BASE_URL validator (forbids localhost/dev URLs)
├── drivers/
│   └── driver_factory.py     # Headless Chrome WebDriver & Appium UiAutomator2 factory
├── pages/                    # Page Object Model (Home, Search, Dashboard, Detail, Report, Favorites, Profile, Admin, Modals)
├── data/
│   └── test_data.py          # 460+ parameterized Selenium cases across 14 modules
├── utils/
│   ├── logger.py             # Console + file logging (automation/logs & Test Results/Logs)
│   ├── screenshot.py         # Automatic PNG screenshot capture on failure
│   ├── retry.py              # Decorator for transient WebDriver retries
│   ├── verify_deployment.py  # Live deployment HTTP 200, CSS/JS/JSON & DOM verification
│   ├── excel_reporter.py     # 6-sheet Automation_Test_Report.xlsx + suite workbooks
│   ├── html_reporter.py      # execution-report.html & dashboard.html generator
│   ├── summary_publisher.py  # execution-results.json, summary.md & $GITHUB_STEP_SUMMARY
│   └── compile_master_report.py # Aggregates parallel job artifacts & enforces 95% pass gate
└── tests/
    ├── conftest.py           # Pytest hooks (xdist-safe aggregation, screenshots, console logs)
    ├── test_selenium_e2e.py  # 460 live Selenium tests (Authentication -> Regression)
    ├── test_appium_android.py# 300 Android Appium UiAutomator2 tests
    ├── test_unit_api.py      # 300 Python backend algorithm unit tests
    ├── test_validation.py    # 300 schema, HTML ID, Firestore rule, manifest & Dart contract tests
    ├── test_load_perf.py     # 300 live HTTPS burst & latency SLA checks
    └── test_deployment.py    # 300 live GitHub Pages deployment & asset checks
```

---

## 2. Repository Configuration (GitHub Pages & Actions)

1. **GitHub Pages Settings**:
   - Open **Repository Settings → Pages**.
   - Set **Build and deployment → Source** to **GitHub Actions**.
2. **Workflow Permissions**:
   - Open **Repository Settings → Actions → General → Workflow permissions**.
   - Select **Read and write permissions** (or rely on workflow-level `contents: read`, `pages: write`, `id-token: write`).
3. **Branch & Environment**:
   - Target branch: `main` (`push` and `pull_request`), plus manual `workflow_dispatch`.
   - Environment: `github-pages` (created automatically by `actions/deploy-pages@v4`).
4. **Secrets & Variables**:
   - **No manual secrets are required** for GitHub Pages deployment (`GITHUB_TOKEN` with `id-token: write` & `pages: write` handles Pages deployment automatically).
   - Optional repository variable: `BASE_URL` (auto-resolved from `steps.deployment.outputs.page_url`, or passed manually in `workflow_dispatch`).

---

## 3. Local Execution Guide

> **Mandatory Rule**: Never set `BASE_URL` to `localhost` or `127.0.0.1` for Selenium; `validate_live_base_url()` enforces a live deployed URL.

```powershell
# 1. Install automation dependencies
python -m pip install -r automation/requirements.txt

# 2. Run Unit & Validation suites locally (300 + 300 tests, generates Excel workbooks)
python -m pytest automation/tests/test_unit_api.py --suite-name=unit -q
python -m pytest automation/tests/test_validation.py --suite-name=validation -q

# 3. Verify live GitHub Pages deployment & run all 460 Selenium tests against LIVE BASE_URL
$env:BASE_URL = "https://madhuroyal24.github.io/crowd-app/"
python -m automation.utils.verify_deployment
python -m pytest -n auto automation/tests/test_selenium_e2e.py --suite-name=selenium -v
```

---

## 4. CI/CD Execution Guide

Push to `main` (or trigger **Actions → Phase 7 - Deploy & Live E2E CI/CD Pipeline → Run workflow**):
1. `build-and-deploy` builds `_site/` from `web_app/`, runs static checks, deploys to GitHub Pages, waits for HTTP 200, and verifies HTML/CSS/JS/JSON assets.
2. Six parallel jobs execute (`Selenium 460`, `Unit 300`, `Validation 300`, `Deployment 300`, `Load 300`, `Appium 300`) and upload 30-day artifacts.
3. `compile-master-report` merges artifacts, writes the GitHub Execution Summary, archives historical results, and passes only if deployment succeeds, overall pass rate >= 95%, and critical failure rate <= 5%.

---

## 5. Troubleshooting Guide

- **GitHub Pages 404 on first run**: Ensure **Settings → Pages → Source** is set to **GitHub Actions** and re-run the workflow.
- **BASE_URL rejected**: Confirm `BASE_URL` starts with `https://` and does not point to `localhost` or `127.0.0.1`.
- **ChromeDriver version mismatch locally**: Selenium 4.20+ uses Selenium Manager automatically; keep Chrome updated or set `CHROME_BIN`.
- **Appium skipped locally**: Ensure Appium 2 (`appium`) and an Android device/emulator are running and set `APPIUM_SERVER_URL=http://127.0.0.1:4723`.
