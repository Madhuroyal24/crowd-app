from selenium.webdriver.common.by import By
from automation.pages.base_page import BasePage


class AuthModal(BasePage):
    MODAL = (By.ID, "authModal")
    TAB_SIGN_IN = (By.ID, "authTabSignIn")
    TAB_SIGN_UP = (By.ID, "authTabSignUp")
    PANEL_SIGN_IN = (By.ID, "authPanelSignIn")
    PANEL_SIGN_UP = (By.ID, "authPanelSignUp")
    PANEL_FORGOT = (By.ID, "authPanelForgot")
    GOOGLE_SIGN_IN_BTN = (By.ID, "googleSignInBtn")
    SIGN_IN_EMAIL = (By.ID, "signInEmail")
    SIGN_IN_PASSWORD = (By.ID, "signInPassword")
    SIGN_IN_SUBMIT = (By.ID, "signInSubmitBtn")
    SIGN_UP_NAME = (By.ID, "signUpName")
    SIGN_UP_EMAIL = (By.ID, "signUpEmail")
    SIGN_UP_PASSWORD = (By.ID, "signUpPassword")
    SIGN_UP_SUBMIT = (By.ID, "signUpSubmitBtn")
    FORGOT_EMAIL = (By.ID, "forgotEmail")
    FORGOT_SUBMIT = (By.ID, "forgotSubmitBtn")


class QuickReportModal(BasePage):
    MODAL = (By.ID, "reportModal")
    VENUE_SELECT = (By.ID, "quickReportVenue")
    CROWD_LEVEL = (By.ID, "quickReportLevel")
    WAIT_SLIDER = (By.ID, "quickWaitSlider")
    WAIT_DISPLAY = (By.ID, "quickWaitDisplay")
    COMMENT = (By.ID, "quickComment")
    SUBMIT_BTN = (By.ID, "quickReportSubmitBtn")


class AddVenueModal(BasePage):
    MODAL = (By.ID, "addVenueModal")
    NAME = (By.ID, "newVenueName")
    CATEGORY = (By.ID, "newVenueCategory")
    ADDRESS = (By.ID, "newVenueAddress")
    CITY = (By.ID, "newVenueCity")
    CROWD_LEVEL = (By.ID, "newVenueCrowdLevel")
    WAIT_TIME = (By.ID, "newVenueWait")
    OPEN_TIME = (By.ID, "newVenueOpenTime")
    BEST_TIME = (By.ID, "newVenueBestTime")
    SUBMIT_BTN = (By.ID, "addVenueSubmitBtn")


class DbConnectModal(BasePage):
    MODAL = (By.ID, "dbModal")
    API_KEY = (By.ID, "dbApiKey")
    PROJECT_ID = (By.ID, "dbProjectId")
    CONNECT_BTN = (By.ID, "dbConnectBtn")
