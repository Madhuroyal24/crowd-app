import functools
import time
from typing import Callable, TypeVar

T = TypeVar("T")


def retry_on_exception(max_attempts: int = 2, delay_seconds: float = 0.5) -> Callable:
    """Retry transient WebDriver or network operations before failing."""
    def decorator(func: Callable[..., T]) -> Callable[..., T]:
        @functools.wraps(func)
        def wrapper(*args, **kwargs) -> T:
            last_exc = None
            for attempt in range(1, max_attempts + 1):
                try:
                    return func(*args, **kwargs)
                except Exception as exc:
                    last_exc = exc
                    if attempt < max_attempts:
                        time.sleep(delay_seconds * attempt)
            raise last_exc  # type: ignore[misc]
        return wrapper
    return decorator
