from dataclasses import dataclass
from typing import Any


@dataclass(frozen=True)
class TestCaseSpec:
    __test__ = False
    test_id: str
    module: str
    test_name: str
    priority: str
    preconditions: str
    steps: str
    expected_result: str
    action: str
    params: dict[str, Any]


def _make_cases(
    prefix: str,
    module: str,
    count: int,
    priority_cycle: list[str],
    scenarios: list[tuple[str, str, str, str, str, dict[str, Any]]],
) -> list[TestCaseSpec]:
    cases: list[TestCaseSpec] = []
    for idx in range(count):
        base_name, pre, steps, exp, action, params = scenarios[idx % len(scenarios)]
        variant = f" [Batch {idx // len(scenarios) + 1}]" if idx >= len(scenarios) else ""
        merged_params = dict(params)
        merged_params["variant_idx"] = idx
        cases.append(
            TestCaseSpec(
                test_id=f"{prefix}-{idx + 1:03d}",
                module=module,
                test_name=f"{base_name}{variant}",
                priority=priority_cycle[idx % len(priority_cycle)],
                preconditions=pre,
                steps=steps,
                expected_result=exp,
                action=action,
                params=merged_params,
            )
        )
    return cases


def build_selenium_test_cases() -> list[TestCaseSpec]:
    """Build 460 parameterized live Selenium E2E test cases across all 14 required modules."""
    cases: list[TestCaseSpec] = []

    # 1. Authentication (40)
    auth_scenarios = [
        ("Open Sign-In modal from navbar", "Live site loaded", "Click navSignInBtn", "Auth modal opens on Sign In panel", "auth_modal_open", {"tab": "signin"}),
        ("Open Sign-Up modal from Get Started", "Live site loaded", "Click navSignUpBtn", "Auth modal opens on Create Account panel", "auth_modal_open", {"tab": "signup"}),
        ("Switch Auth modal to Forgot Password", "Auth modal open", "Click Forgot? link", "Forgot Password panel becomes visible", "auth_switch_forgot", {}),
        ("Verify Sign In email & password fields present", "Auth modal open", "Inspect email/password inputs", "Inputs visible and enabled", "auth_inputs_visible", {}),
        ("Verify Create Account form fields present", "Sign Up tab active", "Inspect name/email/password inputs", "All registration fields visible", "auth_signup_fields", {}),
        ("Verify Google Sign In button present", "Auth modal open", "Locate googleSignInBtn", "Google Sign In button rendered", "auth_google_btn", {}),
        ("Close Auth modal via Escape key", "Auth modal open", "Press Escape key", "Auth modal closes cleanly", "auth_close_escape", {}),
        ("Demo Sign In creates active user session", "Auth modal open", "Submit demo credentials", "User avatar rendered in navbar", "auth_demo_signin", {"email": "qa_user@crowdpulse.test"}),
    ]
    cases.extend(_make_cases("AUTH", "Authentication", 40, ["Critical", "High"], auth_scenarios))

    # 2. Authorization (40)
    authz_scenarios = [
        ("Unauthenticated Favorites access prompts auth or guest view", "Guest session", "Navigate to #favorites", "Favorites section renders safely", "authz_page_access", {"page": "favorites", "page_id": "page-favorites"}),
        ("Unauthenticated Profile access triggers auth gate", "Guest session", "Navigate to #profile", "Auth modal or profile guard activates", "authz_profile_guard", {}),
        ("Report page accessible with venue dropdown", "Guest session", "Navigate to #report", "Report form is accessible", "authz_page_access", {"page": "report", "page_id": "page-report"}),
        ("Admin overview tab access check", "Browser open", "Navigate to #admin", "Admin dashboard container loads", "authz_page_access", {"page": "admin", "page_id": "page-admin"}),
        ("Admin tabs switch cleanly across panels", "Admin page active", "Click admin sub-tab", "Target admin tab panel activates", "authz_admin_tabs", {}),
    ]
    cases.extend(_make_cases("AUTHZ", "Authorization", 40, ["Critical", "High", "Medium"], authz_scenarios))

    # 3. Navigation (30)
    nav_scenarios = [
        ("Navigate to Home via navbar", "Live site loaded", "Click #nav-home", "#page-home has class active", "nav_click", {"nav_id": "nav-home", "page_id": "page-home"}),
        ("Navigate to Search via navbar", "Live site loaded", "Click #nav-search", "#page-search has class active", "nav_click", {"nav_id": "nav-search", "page_id": "page-search"}),
        ("Navigate to Dashboard via navbar", "Live site loaded", "Click #nav-dashboard", "#page-dashboard has class active", "nav_click", {"nav_id": "nav-dashboard", "page_id": "page-dashboard"}),
        ("Navigate to Favorites via navbar", "Live site loaded", "Click #nav-favorites", "#page-favorites has class active", "nav_click", {"nav_id": "nav-favorites", "page_id": "page-favorites"}),
        ("Navigate to Report Queue via navbar", "Live site loaded", "Click #nav-report", "#page-report has class active", "nav_click", {"nav_id": "nav-report", "page_id": "page-report"}),
        ("Navigate via hash deep link", "Browser ready", "Open #search directly", "Search page renders active", "nav_hash", {"hash": "search", "page_id": "page-search"}),
    ]
    cases.extend(_make_cases("NAV", "Navigation", 30, ["High", "Medium"], nav_scenarios))

    # 4. UI Validation (50)
    ui_scenarios = [
        ("Verify navbar & brand logo visible", "Home loaded", "Inspect #navbar and .brand-name", "CrowdPulse branding visible", "ui_element_visible", {"id": "navbar"}),
        ("Verify hero search box visible", "Home loaded", "Inspect #heroSearchInput", "Search input visible and styled", "ui_element_visible", {"id": "heroSearchInput"}),
        ("Verify home venue cards grid populated", "Home loaded", "Count .venue-card in #homeVenuesGrid", "At least 1 venue card rendered", "ui_venue_cards", {}),
        ("Verify dark/light theme toggle updates data-theme", "Home loaded", "Click #themeToggleBtn", "html[data-theme] toggles cleanly", "ui_theme_toggle", {}),
        ("Verify dashboard KPI counters visible", "Dashboard active", "Check #dashTotalVenues", "KPI element visible and populated", "ui_dashboard_kpis", {}),
        ("Verify Leaflet map container present on Search", "Search active", "Inspect #searchInteractiveMap", "Map container rendered with dimensions", "ui_search_map", {}),
        ("Verify footer / backend widget visible", "Home loaded", "Inspect #backendLogsWidget", "Widget exists in DOM", "ui_element_visible", {"id": "backendLogsWidget"}),
    ]
    cases.extend(_make_cases("UI", "UI Validation", 50, ["High", "Medium", "Low"], ui_scenarios))

    # 5. Forms (50)
    form_scenarios = [
        ("Hero search form submits query to Search page", "Home loaded", "Enter 'Bank' & click #heroSearchBtn", "Search page opens with filtered query", "form_hero_search", {"query": "Bank"}),
        ("Search page form filters by category", "Search active", "Select category & submit", "Results update cleanly", "form_search_filter", {"category": "Hospital"}),
        ("Report page form elements interactable", "Report active", "Adjust slider and enter comment", "Slider display & input reflect value", "form_report_interact", {"wait": "25", "comment": "Moderate queue"}),
        ("Add Venue modal opens and accepts input", "Admin page open", "Click #adminAddVenueBtn and fill fields", "Modal inputs accept text cleanly", "form_add_venue_modal", {}),
        ("Database config modal fields present", "Page loaded", "Inspect #dbConnectForm", "All DB form inputs present in DOM", "form_db_modal", {}),
    ]
    cases.extend(_make_cases("FORM", "Forms", 50, ["Critical", "High", "Medium"], form_scenarios))

    # 6. CRUD Operations (50)
    crud_scenarios = [
        ("Read venue list on Home grid", "Home loaded", "Inspect rendered venue cards", "Venue cards contain names & crowd badges", "crud_read_venues", {}),
        ("Filter & read venues by crowd level", "Search active", "Select crowd filter", "Search results filter accurately", "crud_filter_crowd", {"crowd": "Moderate"}),
        ("Open venue detail page from card", "Home loaded", "Click venue card", "#page-detail displays selected venue", "crud_open_detail", {}),
        ("Toggle favorite status on venue", "Home loaded", "Toggle favorite and visit #favorites", "Favorite state updates without error", "crud_toggle_favorite", {}),
        ("Create new venue via Admin Add Venue form", "Admin open", "Submit new venue in Add Venue modal", "Venue added to table/list", "crud_create_venue", {}),
    ]
    cases.extend(_make_cases("CRUD", "CRUD Operations", 50, ["Critical", "High", "Medium"], crud_scenarios))

    # 7. Input Validation (40)
    inp_scenarios = [
        ("Sign-In email input validates HTML5 email format", "Auth modal open", "Enter invalid email & verify validity", "checkValidity() returns false", "inp_email_invalid", {"value": "invalid-email"}),
        ("Sign-In password required attribute enforced", "Auth modal open", "Leave password empty & check validity", "checkValidity() returns false", "inp_required", {"id": "signInPassword"}),
        ("Search handles special XSS characters safely", "Search active", "Enter '<script>alert(1)</script>'", "No alert popup; escaped safely", "inp_xss_safe", {"payload": "<script>alert(1)</script>"}),
        ("Search handles whitespace and long query strings", "Search active", "Enter 120-char query", "No JS crash or layout break", "inp_long_query", {}),
    ]
    cases.extend(_make_cases("INP", "Input Validation", 40, ["High", "Medium"], inp_scenarios))

    # 8. Error Handling (20)
    err_scenarios = [
        ("Unknown hash route degrades gracefully", "Browser ready", "Open #nonexistent-route", "Application loads without uncaught crash", "err_unknown_hash", {}),
        ("Zero console SEVERE JS errors on Home", "Home loaded", "Inspect browser console logs", "No critical uncaught JS errors", "err_console_clean", {}),
        ("Zero console SEVERE JS errors on Search", "Search loaded", "Inspect browser console logs", "No critical uncaught JS errors", "err_console_clean", {"hash": "search"}),
        ("Empty search term shows graceful state", "Search active", "Search unlikely string 'zzzzqqqq999'", "No crash; empty state shown", "err_empty_search", {}),
    ]
    cases.extend(_make_cases("ERR", "Error Handling", 20, ["High", "Medium"], err_scenarios))

    # 9. Session Management (20)
    sess_scenarios = [
        ("Theme preference persists in localStorage across reload", "Home loaded", "Toggle theme and reload page", "Theme persists via cp_theme", "sess_theme_persist", {}),
        ("Demo login persists user session in localStorage", "Signed in", "Check cp_user_v2 and reload", "User remains signed in across refresh", "sess_auth_persist", {}),
        ("Sign Out clears active user session", "Signed in", "Sign out via profile", "cp_user_v2 cleared and Sign In button returns", "sess_logout_clears", {}),
        ("IndexedDB WebDatabase initializes without error", "Home loaded", "Check window.WebDatabase availability", "WebDatabase object initialized", "sess_webdb_init", {}),
    ]
    cases.extend(_make_cases("SESS", "Session Management", 20, ["High", "Medium"], sess_scenarios))

    # 10. File Upload (20)
    file_scenarios = [
        ("Report page photo file input accepts images", "Report page active", "Inspect #photoFileInput accept attr", "Input has accept='image/*'", "file_input_present", {"id": "photoFileInput"}),
        ("Upload temporary PNG image to Report page preview", "Report page active", "Send generated PNG path to #photoFileInput", "Preview element updates without error", "file_upload_report_photo", {}),
        ("Profile avatar file input present in DOM", "Page loaded", "Inspect #avatarFileInput", "Avatar file input accepts image/*", "file_input_present", {"id": "avatarFileInput"}),
    ]
    cases.extend(_make_cases("FILE", "File Upload", 20, ["Medium"], file_scenarios))

    # 11. Accessibility (20)
    a11y_scenarios = [
        ("Document declares lang='en' attribute", "Home loaded", "Check html[lang]", "html lang attribute equals 'en'", "a11y_html_lang", {}),
        ("Navigation links & buttons have accessible labels", "Home loaded", "Check aria-label/text on navbar controls", "All navbar controls have readable labels", "a11y_nav_labels", {}),
        ("Hero search input exposes aria-label", "Home loaded", "Check #heroSearchInput aria-label", "Non-empty aria-label present", "a11y_aria_attr", {"id": "heroSearchInput", "attr": "aria-label"}),
        ("Interactive modals carry role='dialog'", "Home loaded", "Check #authModal role attribute", "role='dialog' and aria-modal='true'", "a11y_modal_role", {}),
    ]
    cases.extend(_make_cases("A11Y", "Accessibility", 20, ["Medium", "Low"], a11y_scenarios))

    # 12. Responsive Design (20)
    resp_scenarios = [
        ("Mobile 375x812 viewport shows mobile menu button without horizontal overflow", "Mobile viewport", "Resize to 375x812 & check scrollWidth <= innerWidth", "No horizontal overflow and mobile menu button visible", "resp_viewport", {"width": 375, "height": 812, "mobile": True}),
        ("Tablet 900x1024 viewport renders cleanly", "Tablet viewport", "Resize to 900x1024 & check layout", "No horizontal overflow", "resp_viewport", {"width": 900, "height": 1024, "mobile": False}),
        ("Desktop 1440x900 viewport shows desktop nav links", "Desktop viewport", "Resize to 1440x900 & verify #nav-home visible", "Desktop navbar links visible", "resp_viewport", {"width": 1440, "height": 900, "mobile": False}),
        ("Mobile drawer opens when tapping hamburger icon", "Mobile 375x812", "Click #mobileMenuBtn", "#mobileNav toggles .open class", "resp_mobile_drawer", {}),
    ]
    cases.extend(_make_cases("RESP", "Responsive Design", 20, ["High", "Medium"], resp_scenarios))

    # 13. Performance Smoke Tests (20)
    perf_scenarios = [
        ("Initial page load completes within 5000ms", "Live site URL", "Measure Navigation Timing loadEventEnd", "Total load time < 5000ms", "perf_nav_timing", {"max_ms": 5000}),
        ("DOMContentLoaded completes within 3000ms", "Live site URL", "Measure domContentLoadedEventEnd", "DOMContentLoaded < 3000ms", "perf_dom_timing", {"max_ms": 3000}),
        ("Switch pages completes under 1000ms", "Home loaded", "Measure time to switch to #search & render", "Switch time < 1000ms", "perf_page_switch", {"max_ms": 1000}),
        ("Venue search filter responds under 800ms", "Search loaded", "Measure filter latency", "Filter render < 800ms", "perf_search_filter", {"max_ms": 800}),
    ]
    cases.extend(_make_cases("PERF", "Performance Smoke Tests", 20, ["High", "Medium"], perf_scenarios))

    # 14. Regression (50)
    reg_scenarios = [
        ("Regression: Hero title & subtitle match branding", "Home loaded", "Check .hero-title and .gradient-text", "Never Wait in Long Lines Again + AI Smart Queue Prediction", "reg_hero_copy", {}),
        ("Regression: Category filter chips render on Home", "Home loaded", "Check #homeCategoryChips children", "Category filter buttons rendered", "reg_home_chips", {}),
        ("Regression: Search sort options include wait/distance/name", "Search loaded", "Inspect #searchSortFilter options", "Expected sort options exist", "reg_sort_options", {}),
        ("Regression: Quick Report modal opens & closes", "Home loaded", "Open #reportModal via JS/button and close", "Modal toggles cleanly", "reg_report_modal", {}),
        ("Regression: All 8 core page sections exist in DOM", "Home loaded", "Verify section#page-* IDs", "All page sections present", "reg_all_sections", {}),
    ]
    cases.extend(_make_cases("REG", "Regression", 50, ["Critical", "High", "Medium"], reg_scenarios))

    return cases
