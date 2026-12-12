from selenium.webdriver.common.by import By
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.support.ui import Select, WebDriverWait
from automation.config.settings import DEFAULT_TIMEOUT
from automation.utils.retry import retry_on_exception


class BasePage:
    """Shared Page Object Model foundation with explicit waits and safe interactions."""

    def __init__(self, driver, base_url: str, timeout: int = DEFAULT_TIMEOUT):
        self.driver = driver
        self.base_url = base_url
        self.wait = WebDriverWait(driver, timeout)

    SPA_PAGES = {"home", "dashboard", "search", "detail", "report", "favorites", "profile", "admin"}

    @retry_on_exception(max_attempts=2, delay_seconds=0.5)
    def open(self, fragment: str = "") -> None:
        frag = fragment.lstrip("#").strip()
        if not frag or frag not in self.SPA_PAGES:
            target = self.base_url if not frag else f"{self.base_url}#{frag}"
            self.driver.get(target)
            self.wait.until(lambda d: d.execute_script("return document.readyState") == "complete")
            return

        if not self.driver.current_url.startswith(self.base_url):
            self.driver.get(self.base_url)
            self.wait.until(lambda d: d.execute_script("return document.readyState") == "complete")

        self.wait.until(lambda d: d.execute_script("return typeof navigateTo === 'function';"))
        self.driver.execute_script("navigateTo(arguments[0]);", frag)
        self.wait.until(lambda d: self.is_page_active(f"page-{frag}"))

    def find_visible(self, locator: tuple[str, str]):
        return self.wait.until(EC.visibility_of_element_located(locator))

    def find_present(self, locator: tuple[str, str]):
        return self.wait.until(EC.presence_of_element_located(locator))

    def find_all(self, locator: tuple[str, str]):
        return self.driver.find_elements(*locator)

    @retry_on_exception(max_attempts=2, delay_seconds=0.3)
    def click(self, locator: tuple[str, str]) -> None:
        el = self.wait.until(EC.element_to_be_clickable(locator))
        self.driver.execute_script("arguments[0].scrollIntoView({block:'center'});", el)
        try:
            el.click()
        except Exception:
            self.driver.execute_script("arguments[0].click();", el)

    def type_text(self, locator: tuple[str, str], value: str, clear_first: bool = True) -> None:
        el = self.find_visible(locator)
        if clear_first:
            el.clear()
        el.send_keys(value)

    def select_by_value(self, locator: tuple[str, str], value: str) -> None:
        el = self.find_visible(locator)
        Select(el).select_by_value(value)

    def get_text(self, locator: tuple[str, str]) -> str:
        return self.find_visible(locator).text.strip()

    def is_visible(self, locator: tuple[str, str], timeout: int = 3) -> bool:
        try:
            WebDriverWait(self.driver, timeout).until(EC.visibility_of_element_located(locator))
            return True
        except Exception:
            return False

    def is_page_active(self, page_id: str) -> bool:
        el = self.find_present((By.ID, page_id))
        return "active" in (el.get_attribute("class") or "")

    def get_theme(self) -> str:
        return self.driver.execute_script("return document.documentElement.getAttribute('data-theme');") or ""

    def get_console_errors(self) -> list[str]:
        try:
            logs = self.driver.get_log("browser")
            return [entry["message"] for entry in logs if entry.get("level") == "SEVERE"]
        except Exception:
            return []
