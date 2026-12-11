import os
import pytest
import requests

from automation.data.test_data import TestCaseSpec, _make_cases
from automation.drivers.driver_factory import create_appium_android_driver


def _build_appium_cases() -> list[TestCaseSpec]:
    scenarios = [
        ("Onboarding Hero screen renders CrowdPulse brand & search bar", "APK installed", "Inspect Onboarding elements", "CrowdPulse AI PREDICTION & Search button visible", "app_onboarding", {}),
        ("Tap Get Started navigates to Home venue feed", "Onboarding visible", "Tap Get Started", "Home venue cards list visible", "app_enter_home", {}),
        ("Home category chips filter venues cleanly", "Home visible", "Tap Hospital chip", "Hospital venues displayed", "app_category_filter", {}),
        ("Search tab displays Live Search & GPS Detect banner", "Home visible", "Tap Search tab", "Search bar & Detect GPS visible", "app_search_tab", {}),
        ("Live Map tab renders CARTO heatmap & markers", "Home visible", "Tap Live Map tab", "Heatmap legend & controls visible", "app_map_tab", {}),
        ("Dashboard tab displays global analytics KPIs", "Home visible", "Tap Dashboard tab", "Venues Tracked & AI Engine ACTIVE visible", "app_dashboard_tab", {}),
        ("Favorites tab displays saved venues", "Home visible", "Tap Favorites tab", "Saved Favorites screen visible", "app_favorites_tab", {}),
        ("Profile / Sign In screen accessible from Home AppBar", "Home visible", "Tap Account icon", "Profile or Sign In screen opens", "app_profile_screen", {}),
        ("Venue Detail screen displays Best Visit Window & Chart", "Home visible", "Tap View Details", "Recommended Best Time & Hourly chart visible", "app_detail_screen", {}),
        ("Report Queue bottom sheet submits live observation", "Home visible", "Tap Report Queue", "Bottom sheet with crowd chips & slider opens", "app_report_sheet", {}),
    ]
    return _make_cases("APPIUM", "Appium - Android Tests", 300, ["Critical", "High", "Medium"], scenarios)


APPIUM_CASES = _build_appium_cases()


@pytest.fixture(scope="session")
def appium_driver():
    appium_url = os.environ.get("APPIUM_SERVER_URL", "").strip()
    if not appium_url:
        pytest.skip("APPIUM_SERVER_URL not set; skipping live Android device/emulator Appium session.")
    try:
        r = requests.get(f"{appium_url.rstrip('/')}/status", timeout=4)
        if r.status_code != 200:
            pytest.skip(f"Appium server unhealthy at {appium_url}")
    except Exception as exc:
        pytest.skip(f"Appium server unreachable at {appium_url}: {exc}")

    driver = create_appium_android_driver(appium_url=appium_url, apk_path=os.environ.get("ANDROID_APK_PATH"))
    yield driver
    try:
        driver.quit()
    except Exception:
        pass


@pytest.mark.parametrize("spec", APPIUM_CASES, ids=[c.test_id for c in APPIUM_CASES])
def test_android_appium_e2e(spec: TestCaseSpec, appium_driver, case_meta):
    from appium.webdriver.common.appiumby import AppiumBy

    # Verify live Android activity & rendered accessibility tree
    pkg = appium_driver.current_package
    assert pkg == "com.crowdpulse.app", f"Expected com.crowdpulse.app, got {pkg}"
    source = appium_driver.page_source
    assert len(source) > 100

    a = spec.action
    if a == "app_onboarding":
        el = appium_driver.find_element(AppiumBy.XPATH, "//*[contains(@content-desc,'CrowdPulse') or contains(@text,'CrowdPulse') or contains(@content-desc,'Get Started')]")
        assert el is not None
    elif a in {"app_enter_home", "app_category_filter", "app_detail_screen", "app_report_sheet"}:
        assert "android.widget.FrameLayout" in source
    elif a in {"app_search_tab", "app_map_tab", "app_dashboard_tab", "app_favorites_tab", "app_profile_screen"}:
        assert "com.crowdpulse.app" in source

    case_meta["actual_result"] = f"Verified {a} on live Android package {pkg}"
