import math
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
import pytest

PROJECT_ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT_ROOT / "web_app"))

import server  # noqa: E402
from automation.data.test_data import TestCaseSpec, _make_cases


def _build_unit_cases() -> list[TestCaseSpec]:
    scenarios = [
        ("Haversine identical coordinates return 0.0 km", "server.py loaded", "Call haversine_km(lat, lng, lat, lng)", "Distance == 0.0", "haversine_zero", {}),
        ("Haversine Bangalore-to-Chennai distance ~290 km", "server.py loaded", "Call haversine_km(12.9716, 77.5946, 13.0827, 80.2707)", "Distance between 280 and 300 km", "haversine_blr_che", {}),
        ("Haversine handles None coordinates gracefully", "server.py loaded", "Call haversine_km(None, 77.5, 13.0, 80.2)", "Fallback distance 999.0 returned", "haversine_none", {}),
        ("derive_crowd_level classifies score < 0.35 as Low", "server.py loaded", "Call derive_crowd_level(0.20)", "Returns 'Low'", "derive_low", {}),
        ("derive_crowd_level classifies 0.35 <= score < 0.65 as Moderate", "server.py loaded", "Call derive_crowd_level(0.50)", "Returns 'Moderate'", "derive_mod", {}),
        ("derive_crowd_level classifies 0.65 <= score < 0.85 as High", "server.py loaded", "Call derive_crowd_level(0.75)", "Returns 'High'", "derive_high", {}),
        ("derive_crowd_level classifies score >= 0.85 as Very High", "server.py loaded", "Call derive_crowd_level(0.92)", "Returns 'Very High'", "derive_vhigh", {}),
        ("evaluate_venue_crowd returns INSUFFICIENT_DATA with no observations", "Empty obs list", "Call evaluate_venue_crowd", "dataState == INSUFFICIENT_DATA", "eval_empty", {}),
        ("evaluate_venue_crowd returns STALE_DATA when observations expired", "Old timestamp", "Call evaluate_venue_crowd", "dataState == STALE_DATA", "eval_stale", {}),
        ("evaluate_venue_crowd computes LIVE_OBSERVATIONS for fresh input", "Fresh timestamp", "Call evaluate_venue_crowd", "dataState == LIVE_OBSERVATIONS", "eval_live", {}),
        ("generate_venue_prediction enforces MIN_OBSERVATIONS_FOR_PREDICTION", "2 samples", "Call generate_venue_prediction", "hasSufficientData == False", "pred_insufficient", {}),
        ("generate_venue_prediction produces VALIDATED_FORECAST for 3+ samples", "4 matching samples", "Call generate_venue_prediction", "status == VALIDATED_FORECAST", "pred_valid", {}),
        ("RateLimiter allows within quota and blocks above limit", "limit=2", "Call is_allowed 3 times", "First 2 True, 3rd False", "rate_limiter", {}),
        ("classify_osm_category maps hospital & university tags", "OSM tags", "Call classify_osm_category", "Human-friendly category returned", "osm_classify", {}),
        ("estimate_crowd_at_coordinates returns valid ST-MSI structure", "Coordinates in India", "Call estimate_crowd_at_coordinates", "areaCrowdLevel & confidence present", "st_msi", {}),
    ]
    return _make_cases("UNIT", "Unit Tests - API", 300, ["Critical", "High", "Medium"], scenarios)


UNIT_CASES = _build_unit_cases()


@pytest.mark.parametrize("spec", UNIT_CASES, ids=[c.test_id for c in UNIT_CASES])
def test_backend_unit(spec: TestCaseSpec, case_meta):
    a = spec.action
    vidx = spec.params["variant_idx"]

    if a == "haversine_zero":
        lat = 12.9716 + (vidx % 10) * 0.01
        lng = 77.5946 + (vidx % 10) * 0.01
        assert server.haversine_km(lat, lng, lat, lng) == 0.0
    elif a == "haversine_blr_che":
        d = server.haversine_km(12.9716, 77.5946, 13.0827, 80.2707)
        assert 280.0 <= d <= 300.0
    elif a == "haversine_none":
        assert server.haversine_km(None, 77.5, 13.0, 80.2) == 999.0
    elif a == "derive_low":
        score = round((vidx % 34) / 100.0, 2)
        assert server.derive_crowd_level(score) == "Low"
    elif a == "derive_mod":
        score = round(0.35 + (vidx % 30) / 100.0, 2)
        assert server.derive_crowd_level(score) == "Moderate"
    elif a == "derive_high":
        score = round(0.65 + (vidx % 20) / 100.0, 2)
        assert server.derive_crowd_level(score) == "High"
    elif a == "derive_vhigh":
        score = round(0.85 + (vidx % 15) / 100.0, 2)
        assert server.derive_crowd_level(score) == "Very High"
    elif a == "eval_empty":
        res = server.evaluate_venue_crowd({"id": "v_none"}, [])
        assert res["dataState"] == "INSUFFICIENT_DATA" and res["confidence"] == 0.0
    elif a == "eval_stale":
        old_ms = int(time.time() * 1000) - (server.OBSERVATION_FRESHNESS_MINUTES + 60) * 60 * 1000
        obs = [{"venueId": "v1", "crowdLevel": "High", "waitingTime": 22, "timestamp": old_ms, "verified": True}]
        res = server.evaluate_venue_crowd({"id": "v1", "confidence": 0.8}, obs)
        assert res["dataState"] == "STALE_DATA" and res["freshObservationCount"] == 0
    elif a == "eval_live":
        now_ms = int(time.time() * 1000) - 60000
        obs = [
            {"venueId": "v1", "crowdLevel": "High", "waitingTime": 25, "source": "sensor", "timestamp": now_ms, "verified": True},
            {"venueId": "v1", "crowdLevel": "High", "waitingTime": 28, "source": "user", "timestamp": now_ms, "verified": True},
        ]
        res = server.evaluate_venue_crowd({"id": "v1", "capacity": 100}, obs)
        assert res["dataState"] == "LIVE_OBSERVATIONS" and res["currentCrowd"] == "High" and res["currentOccupancyPct"] is not None
    elif a == "pred_insufficient":
        now_ms = int(time.time() * 1000)
        obs = [{"venueId": "v1", "crowdLevel": "Low", "waitingTime": 4, "timestamp": now_ms, "verified": True}]
        res = server.generate_venue_prediction({"id": "v1"}, obs, target_dt=datetime.now(timezone.utc))
        assert res["hasSufficientData"] is False and res["status"] == "INSUFFICIENT_HISTORICAL_DATA"
    elif a == "pred_valid":
        now_dt = datetime.now(timezone.utc)
        now_ms = int(now_dt.timestamp() * 1000)
        obs = [
            {"venueId": "v1", "crowdLevel": "Moderate", "waitingTime": 12 + i, "timestamp": now_ms - i * 1000, "verified": True}
            for i in range(4)
        ]
        res = server.generate_venue_prediction({"id": "v1", "capacity": 200}, obs, target_dt=now_dt)
        assert res["hasSufficientData"] is True and res["status"] == "VALIDATED_FORECAST" and math.isfinite(res["confidence"])
    elif a == "rate_limiter":
        rl = server.RateLimiter(limit=2)
        assert rl.is_allowed("203.0.113.10") is True
        assert rl.is_allowed("203.0.113.10") is True
        assert rl.is_allowed("203.0.113.10") is False
    elif a == "osm_classify":
        assert "Hospital" in server.classify_osm_category({"class": "amenity", "type": "hospital"})
        assert "College" in server.classify_osm_category({"class": "amenity", "type": "university"})
    elif a == "st_msi":
        res = server.estimate_crowd_at_coordinates(12.9756, 77.6094, radius_km=4.0)
        assert res["status"] == "success" and res["areaCrowdLevel"] in {"Low", "Moderate", "High", "Very High"}
    case_meta["actual_result"] = f"Verified {a}"
