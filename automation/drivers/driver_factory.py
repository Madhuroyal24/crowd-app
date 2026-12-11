import os
from selenium import webdriver
from selenium.webdriver.chrome.options import Options as ChromeOptions
from automation.config.settings import HEADLESS, DEFAULT_TIMEOUT


def create_chrome_driver(viewport_width: int = 1440, viewport_height: int = 900) -> webdriver.Chrome:
    """Create a configured Chrome WebDriver instance for live E2E execution."""
    options = ChromeOptions()
    if HEADLESS:
        options.add_argument("--headless=new")
    options.add_argument("--no-sandbox")
    options.add_argument("--disable-dev-shm-usage")
    options.add_argument("--disable-gpu")
    options.add_argument(f"--window-size={viewport_width},{viewport_height}")
    options.add_argument("--disable-notifications")
    options.add_argument("--ignore-certificate-errors")
    options.set_capability("goog:loggingPrefs", {"browser": "ALL"})

    chrome_bin = os.environ.get("CHROME_BIN")
    if chrome_bin:
        options.binary_location = chrome_bin

    driver = webdriver.Chrome(options=options)
    driver.set_page_load_timeout(DEFAULT_TIMEOUT * 2)
    driver.implicitly_wait(0)  # Enforce explicit waits across POM
    return driver


def create_appium_android_driver(
    appium_url: str | None = None,
    apk_path: str | None = None,
    app_package: str = "com.crowdpulse.app",
    app_activity: str = "com.crowdpulse.app.MainActivity",
):
    """Create an Appium 2 UiAutomator2 Android WebDriver when Appium Server is running."""
    from appium import webdriver as appium_webdriver
    from appium.options.android import UiAutomator2Options

    options = UiAutomator2Options()
    options.platform_name = "Android"
    options.automation_name = "UiAutomator2"
    options.device_name = os.environ.get("ANDROID_DEVICE_NAME", "Android Emulator")
    options.app_package = app_package
    options.app_activity = app_activity
    options.auto_grant_permissions = True
    options.no_reset = True
    if apk_path:
        options.app = apk_path

    server = appium_url or os.environ.get("APPIUM_SERVER_URL", "http://127.0.0.1:4723")
    return appium_webdriver.Remote(server, options=options)
