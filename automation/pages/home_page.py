from selenium.webdriver.common.by import By
from automation.pages.base_page import BasePage


class HomePage(BasePage):
    NAVBAR = (By.ID, "navbar")
    NAV_HOME = (By.ID, "nav-home")
    NAV_SEARCH = (By.ID, "nav-search")
    NAV_DASHBOARD = (By.ID, "nav-dashboard")
    NAV_FAVORITES = (By.ID, "nav-favorites")
    NAV_REPORT = (By.ID, "nav-report")
    NAV_ADMIN = (By.ID, "nav-admin")
    THEME_TOGGLE = (By.ID, "themeToggleBtn")
    AUTH_NAV_AREA = (By.ID, "authNavArea")
    NAV_SIGN_IN_BTN = (By.ID, "navSignInBtn")
    NAV_SIGN_UP_BTN = (By.ID, "navSignUpBtn")
    MOBILE_MENU_BTN = (By.ID, "mobileMenuBtn")
    MOBILE_NAV = (By.ID, "mobileNav")

    HERO_SEARCH_INPUT = (By.ID, "heroSearchInput")
    HERO_SEARCH_BTN = (By.ID, "heroSearchBtn")
    HERO_GPS_BTN = (By.ID, "heroGpsBtn")
    HERO_SUGGESTIONS = (By.ID, "heroSearchSuggestions")
    HERO_CATEGORY_CHIPS = (By.ID, "heroCategoryChips")
    HOME_CATEGORY_CHIPS = (By.ID, "homeCategoryChips")
    HOME_VENUES_GRID = (By.ID, "homeVenuesGrid")
    VENUE_CARDS = (By.CSS_SELECTOR, "#homeVenuesGrid .venue-card")
    CTA_SIGN_UP_BTN = (By.ID, "ctaSignUpBtn")
    CTA_BROWSE_BTN = (By.ID, "ctaBrowseBtn")

    def open_home(self) -> None:
        self.open("")
        self.find_visible(self.NAVBAR)

    def navigate_nav(self, nav_locator: tuple[str, str]) -> None:
        self.click(nav_locator)

    def search_from_hero(self, query: str) -> None:
        self.type_text(self.HERO_SEARCH_INPUT, query)
        self.click(self.HERO_SEARCH_BTN)

    def toggle_theme(self) -> str:
        self.click(self.THEME_TOGGLE)
        return self.get_theme()

    def get_venue_cards_count(self) -> int:
        return len(self.find_all(self.VENUE_CARDS))
