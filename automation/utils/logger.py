import logging
from datetime import datetime
from pathlib import Path
from automation.config.settings import LOGS_DIR, LOG_RESULTS_DIR, ensure_output_dirs


def get_logger(name: str = "crowdpulse.e2e") -> logging.Logger:
    """Create a structured logger writing to both automation/logs and Test Results/Logs."""
    ensure_output_dirs()
    logger = logging.getLogger(name)
    if logger.handlers:
        return logger

    logger.setLevel(logging.INFO)
    fmt = logging.Formatter(
        "%(asctime)s [%(levelname)s] %(name)s - %(message)s",
        datefmt="%Y-%m-%d %H:%M:%S",
    )

    console = logging.StreamHandler()
    console.setFormatter(fmt)
    logger.addHandler(console)

    stamp = datetime.now().strftime("%Y%m%d")
    for log_dir in (LOGS_DIR, LOG_RESULTS_DIR):
        fh = logging.FileHandler(Path(log_dir) / f"execution_{stamp}.log", encoding="utf-8")
        fh.setFormatter(fmt)
        logger.addHandler(fh)

    return logger
