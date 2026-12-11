from selenium.webdriver.common.by import By
from automation.pages.base_page import BasePage


class SearchPage(BasePage):
    PAGE = (By.ID, "page-search")
    SEARCH_INPUT = (By.ID, "searchInput")
    SEARCH_BTN = (By.ID, "searchBtn")
    SEARCH_GPS_BTN = (By.ID, "searchGpsBtn")
    SUGGESTIONS = (By.ID, "searchPageSuggestions")
    CATEGORY_FILTER = (By.ID, "searchCategoryFilter")
    CROWD_FILTER = (By.ID, "searchCrowdFilter")
    SORT_FILTER = (By.ID, "searchSortFilter")
    SEARCH_MAP = (By.ID, "searchInteractiveMap")
    MAP_COORD_TAG = (By.ID, "searchMapCoordTag")
    RESULTS_GRID = (By.ID, "searchResultsGrid")
    RESULT_CARDS = (By.CSS_SELECTOR, "#searchResultsGrid .venue-card")
    SEARCH_META = (By.ID, "searchMeta")

    def open_search(self) -> None:
        self.open("search")
        self.find_visible(self.SEARCH_INPUT)

    def perform_search(self, query: str) -> None:
        self.type_text(self.SEARCH_INPUT, query)
        if self.is_visible(self.SEARCH_BTN, timeout=2):
            self.click(self.SEARCH_BTN)

    def filter_category(self, category: str) -> None:
        self.select_by_value(self.CATEGORY_FILTER, category)

    def filter_crowd(self, crowd: str) -> None:
        self.select_by_value(self.CROWD_FILTER, crowd)

    def sort_by(self, sort_val: str) -> None:
        self.select_by_value(self.SORT_FILTER, sort_val)
