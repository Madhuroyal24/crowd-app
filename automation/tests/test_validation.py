import json
import re
from pathlib import Path
import pytest

from automation.data.test_data import TestCaseSpec, _make_cases

PROJECT_ROOT = Path(__file__).resolve().parents[2]
DB_DATA = json.loads((PROJECT_ROOT / "web_app" / "database.json").read_text(encoding="utf-8"))
HTML_TEXT = (PROJECT_ROOT / "web_app" / "index.html").read_text(encoding="utf-8")
RULES_TEXT = (PROJECT_ROOT / "firestore.rules").read_text(encoding="utf-8")
MANIFEST_TEXT = (PROJECT_ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml").read_text(encoding="utf-8")


def _build_validation_cases() -> list[TestCaseSpec]:
    scenarios = [
        ("Catalog venue schema has valid id, name, coordinates", "database.json loaded", "Inspect venue item", "Required fields & lat/lng bounds valid", "val_venue_schema", {}),
        ("Observation record schema has valid crowdLevel & waitTime", "database.json loaded", "Inspect observation item", "crowdLevel in allowed set & wait in [0,360]", "val_obs_schema", {}),
        ("Web DOM contains required CrowdPulse form/nav IDs", "index.html loaded", "Check element ID presence", "Element ID found in index.html", "val_html_id", {}),
        ("Firestore rules declare ownership & crowd validation helpers", "firestore.rules loaded", "Check rule helper definitions", "isAuthenticated, isOwner, isValidCrowdLevel present", "val_firestore_rules", {}),
        ("AndroidManifest declares internet & GPS permissions", "AndroidManifest.xml loaded", "Check uses-permission tags", "INTERNET & ACCESS_FINE_LOCATION present", "val_manifest_perms", {}),
        ("Dart route and screen contracts present", "lib/ directory present", "Check core Dart files exist", "All core Dart modules exist", "val_dart_files", {}),
        ("ApiService uses Content-Length on POST and live SSE events", "api_service.dart loaded", "Check _postJson & _ensureSSEConnection", "Proper POST & SSE implementation verified", "val_api_service", {}),
        ("MapScreen configures CARTO API key tile URL", "map_screen.dart loaded", "Check ?key= in MapScreen", "CARTO API key configured", "val_map_carto", {}),
    ]
    return _make_cases("VAL", "Validation Tests", 300, ["Critical", "High", "Medium"], scenarios)


VAL_CASES = _build_validation_cases()
REQUIRED_IDS = ["navbar", "app", "page-home", "page-search", "page-dashboard", "page-favorites", "page-report", "page-profile", "page-admin", "authModal", "reportModal"]
DART_FILES = [
    "lib/main.dart",
    "lib/config/routes.dart",
    "lib/config/theme.dart",
    "lib/services/api_service.dart",
    "lib/providers/location_provider.dart",
    "lib/providers/auth_provider.dart",
    "lib/views/onboarding/onboarding_screen.dart",
    "lib/views/home/home_screen.dart",
    "lib/views/search/search_screen.dart",
    "lib/views/map/map_screen.dart",
    "lib/views/profile/profile_screen.dart",
]


@pytest.mark.parametrize("spec", VAL_CASES, ids=[c.test_id for c in VAL_CASES])
def test_project_validation(spec: TestCaseSpec, case_meta):
    a = spec.action
    vidx = spec.params["variant_idx"]

    if a == "val_venue_schema":
        venues = DB_DATA.get("venues", [])
        assert len(venues) >= 35
        v = venues[vidx % len(venues)]
        assert v.get("id") and v.get("name") and v.get("category")
        assert -90 <= float(v["lat"]) <= 90 and -180 <= float(v["lng"]) <= 180
    elif a == "val_obs_schema":
        obs = DB_DATA.get("observations", [])
        assert len(obs) > 0
        o = obs[vidx % len(obs)]
        assert o.get("crowdLevel") in {"Low", "Moderate", "High", "Very High"}
        assert 0 <= int(o.get("waitingTime", 0)) <= 360
    elif a == "val_html_id":
        target_id = REQUIRED_IDS[vidx % len(REQUIRED_IDS)]
        assert f'id="{target_id}"' in HTML_TEXT
    elif a == "val_firestore_rules":
        assert "isAuthenticated()" in RULES_TEXT and "isOwner(" in RULES_TEXT and "isValidCrowdLevel(" in RULES_TEXT
    elif a == "val_manifest_perms":
        assert "android.permission.INTERNET" in MANIFEST_TEXT and "android.permission.ACCESS_FINE_LOCATION" in MANIFEST_TEXT
    elif a == "val_dart_files":
        rel = DART_FILES[vidx % len(DART_FILES)]
        assert (PROJECT_ROOT / rel).exists(), f"Missing {rel}"
    elif a == "val_api_service":
        txt = (PROJECT_ROOT / "lib" / "services" / "api_service.dart").read_text(encoding="utf-8")
        assert "contentLength" in txt and "/api/locations/suggest" in txt and "/api/stream" in txt
    elif a == "val_map_carto":
        txt = (PROJECT_ROOT / "lib" / "views" / "map" / "map_screen.dart").read_text(encoding="utf-8")
        assert "basemaps.cartocdn.com" in txt and "?key=" in txt and not re.search(r"TODO_KEY", txt)
    case_meta["actual_result"] = f"Validated {a}"
