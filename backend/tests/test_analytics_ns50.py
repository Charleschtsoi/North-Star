"""NS-50 acceptance smoke — Analytics core funnel + Mixpanel + dashboard.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
TESTS = ROOT / "ios" / "NorthStarTests"
DOCS = ROOT / "docs" / "analytics"

CORE_EVENTS = [
    "signup",
    "birth_submit",
    "chart_view_bazi",
    "chart_view_ziwei",
    "daily_open",
    "push_opt_in",
    "friend_add",
    "paywall_view",
]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: core funnel events ---


def test_analytics_event_enum_lists_core_funnel():
    src = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    for name in CORE_EVENTS:
        assert name in src, f"missing event name {name}"
    assert "static let coreFunnel" in src
    assert 'case signup' in src
    assert 'case birthSubmit = "birth_submit"' in src
    assert 'case chartViewBazi = "chart_view_bazi"' in src
    assert 'case chartViewZiwei = "chart_view_ziwei"' in src
    assert 'case dailyOpen = "daily_open"' in src
    assert 'case pushOptIn = "push_opt_in"' in src
    assert 'case friendAdd = "friend_add"' in src
    assert 'case paywallView = "paywall_view"' in src


def test_xctest_asserts_core_event_names():
    tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    for name in CORE_EVENTS:
        assert f'"{name}"' in tests
    assert "testCoreFunnelEventNamesMatchAcceptance" in tests


# --- AC: Mixpanel wired ---


def test_mixpanel_http_client_wired():
    client = _read("ios/NorthStar/Analytics/AnalyticsClient.swift")
    assert "final class MixpanelHTTPClient" in client
    assert "api.mixpanel.com/track" in client
    assert "api.mixpanel.com/engage" in client
    assert "isRemoteWired" in client
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "MixpanelHTTPClient" in service
    assert "bootstrap" in service
    assert "mixpanelToken" in service


def test_info_plist_and_xcconfig_expose_mixpanel_token():
    plist = _read("ios/NorthStar/Info.plist")
    assert "<key>MIXPANEL_TOKEN</key>" in plist
    assert "$(MIXPANEL_TOKEN)" in plist
    assert "<!--" not in plist
    shared = _read("ios/Config/Shared.xcconfig")
    assert "MIXPANEL_TOKEN = unset" in shared
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert 'raw == "unset"' in service
    for cfg in ("Debug", "Staging", "Release"):
        text = _read(f"ios/Config/{cfg}.xcconfig")
        assert "MIXPANEL_TOKEN =" not in text


def test_app_bootstraps_analytics():
    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "AnalyticsService.bootstrap" in app


# --- AC: Dashboard D7 / DAU-MAU / dual-toggle ---


def test_dashboard_json_has_required_metrics():
    path = DOCS / "core_funnel_dashboard.json"
    assert path.is_file()
    data = json.loads(path.read_text(encoding="utf-8"))
    assert data["id"] == "northstar_core_growth"
    assert data["provider"] == "mixpanel"
    assert set(data["core_events"]) == set(CORE_EVENTS)
    metric_ids = {m["id"] for m in data["metrics"]}
    assert metric_ids == {"d7_retention", "dau_mau", "dual_toggle_usage"}
    dual = next(m for m in data["metrics"] if m["id"] == "dual_toggle_usage")
    assert "chart_view_bazi" in dual["primary_events"]
    assert "chart_view_ziwei" in dual["primary_events"]


def test_swift_dashboard_mirrors_json_metric_ids():
    dash = _read("ios/NorthStar/Analytics/AnalyticsDashboard.swift")
    assert 'id: "d7_retention"' in dash
    assert 'id: "dau_mau"' in dash
    assert 'id: "dual_toggle_usage"' in dash
    assert "requiredMetricIds" in dash
    assert "coreGrowth" in dash


# --- Call-site wiring ---


def test_call_sites_emit_funnel_events():
    pairs = [
        ("ios/NorthStar/App/AppEnvironment.swift", "trackSignup"),
        ("ios/NorthStar/Views/OnboardingView.swift", "trackBirthSubmit"),
        ("ios/NorthStar/Navigation/ChartSystemStore.swift", "trackChartView"),
        ("ios/NorthStar/Views/ChartHomeView.swift", "trackCurrentChartView"),
        ("ios/NorthStar/Views/DailyHomeView.swift", "trackDailyOpen"),
        ("ios/NorthStar/Services/PushNotificationService.swift", "trackPushOptIn"),
        ("ios/NorthStar/Views/MatchHomeView.swift", "trackFriendAdd"),
        ("ios/NorthStar/Views/SoftPaywallView.swift", "trackPaywallView"),
    ]
    for rel, needle in pairs:
        text = _read(rel)
        assert needle in text, f"{rel} missing {needle}"
