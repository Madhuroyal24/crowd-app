from selenium.webdriver.common.by import By
from automation.pages.base_page import BasePage


class DashboardPage(BasePage):
    PAGE = (By.ID, "page-dashboard")
    REPORT_BTN = (By.ID, "dashReportBtn")
    TOTAL_VENUES = (By.ID, "dashTotalVenues")
    LOW_COUNT = (By.ID, "dashLowCount")
    REPORTS_COUNT = (By.ID, "dashReportsCount")
    FAV_COUNT = (By.ID, "dashFavCount")
    VENUES_GRID = (By.ID, "dashVenuesGrid")
    RECENT_REPORTS = (By.ID, "dashRecentReports")


class DetailPage(BasePage):
    PAGE = (By.ID, "page-detail")
    CONTAINER = (By.ID, "detailContainer")


class ReportPage(BasePage):
    PAGE = (By.ID, "page-report")
    FORM = (By.ID, "reportPageForm")
    VENUE_SELECT = (By.ID, "reportVenueSelect")
    CROWD_LEVEL = (By.ID, "reportCrowdLevel")
    WAIT_SLIDER = (By.ID, "reportWaitSlider")
    WAIT_DISPLAY = (By.ID, "reportWaitDisplay")
    COMMENT = (By.ID, "reportComment")
    UPLOAD_ZONE = (By.ID, "uploadZone")
    PHOTO_INPUT = (By.ID, "photoFileInput")
    SUBMIT_BTN = (By.ID, "reportSubmitBtn")


class FavoritesPage(BasePage):
    PAGE = (By.ID, "page-favorites")
    ADD_MORE_BTN = (By.ID, "addMoreFavsBtn")
    GRID = (By.ID, "favoritesGrid")


class ProfilePage(BasePage):
    PAGE = (By.ID, "page-profile")
    AVATAR_CIRCLE = (By.ID, "profileAvatarCircle")
    AVATAR_INPUT = (By.ID, "avatarFileInput")
    DISPLAY_NAME = (By.ID, "profileDisplayName")
    EMAIL_DISPLAY = (By.ID, "profileEmailDisplay")
    NAME_INPUT = (By.ID, "profileNameInput")
    EMAIL_INPUT = (By.ID, "profileEmailInput")
    SAVE_BTN = (By.ID, "profileSaveBtn")
    LOGOUT_BTN = (By.ID, "profileLogoutBtn")
    TOGGLE_QUEUE_ALERTS = (By.ID, "toggleQueueAlerts")
    TOGGLE_FAV_UPDATES = (By.ID, "toggleFavUpdates")
    TOGGLE_WEEKLY_DIGEST = (By.ID, "toggleWeeklyDigest")


class AdminPage(BasePage):
    PAGE = (By.ID, "page-admin")
    NAV_OVERVIEW = (By.ID, "adminNav-overview")
    NAV_VENUES = (By.ID, "adminNav-venues")
    NAV_USERS = (By.ID, "adminNav-users")
    NAV_REPORTS = (By.ID, "adminNav-reports")
    NAV_ANALYTICS = (By.ID, "adminNav-analytics")
    NAV_NOTIFY = (By.ID, "adminNav-notify")
    NAV_CATEGORIES = (By.ID, "adminNav-categories")
    ADD_VENUE_BTN = (By.ID, "adminAddVenueBtn")
    VENUE_SEARCH = (By.ID, "adminVenueSearch")
    VENUE_CAT_FILTER = (By.ID, "adminVenueCategoryFilter")
    VENUES_TABLE_BODY = (By.ID, "adminVenuesTableBody")
    SEND_NOTIF_BTN = (By.ID, "sendNotifBtn")
    NOTIF_TITLE = (By.ID, "notifTitle")
    NOTIF_MSG = (By.ID, "notifMsg")
    ADD_CAT_BTN = (By.ID, "adminAddCatBtn")
