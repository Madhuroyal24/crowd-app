import re
from datetime import datetime
from pathlib import Path
from automation.config.settings import SCREENSHOTS_DIR, SCREENSHOT_RESULTS_DIR, ensure_output_dirs


def _safe_name(name: str) -> str:
    return re.sub(r"[^A-Za-z0-9._-]+", "_", name).strip("_")[:100]


def capture_screenshot(driver, test_id: str, suffix: str = "fail") -> str | None:
    """Save screenshot to both automation/screenshots and Test Results/Screenshots."""
    if driver is None:
        return None
    ensure_output_dirs()
    stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    filename = f"{_safe_name(test_id)}_{suffix}_{stamp}.png"
    primary_path = Path(SCREENSHOT_RESULTS_DIR) / filename
    secondary_path = Path(SCREENSHOTS_DIR) / filename
    try:
        driver.save_screenshot(str(primary_path))
        secondary_path.write_bytes(primary_path.read_bytes())
        return str(primary_path)
    except Exception:
        return None
