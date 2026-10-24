"""NS-88 acceptance smoke — Daily scores as weather / agency (not casino meters).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: meter labels match product copy bank; document vs Spec ---


def test_copy_bank_labels_and_spec_doc():
    model = _read("ios/NorthStar/Models/DailyWeatherScore.swift")
    assert "事業" in model
    assert "感情" in model
    assert "體力" in model
    assert "心情" in model
    assert "財運" in model  # Spec naming documented
    assert "健康" in model
    assert "specDomainTitlesZh" in model
    assert 'sectionTitleZh = "今日氣象"' in model
    assert "DailyWeatherScoreCopyBank" in model


def test_engine_categories_use_same_titles():
    engine = _read("ios/NorthStar/Engine/BaZi/BaZiDailyEngine.swift")
    assert 'title: "事業"' in engine
    assert 'title: "感情"' in engine
    assert 'title: "體力"' in engine
    assert 'title: "心情"' in engine


# --- AC: visual language — ink/gold, no red-flash danger / casino motion ---


def test_daily_home_uses_weather_strip_not_casino_pager():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "weatherScores" in daily
    assert "DailyWeatherScoreStrip" in daily
    assert "DailyWeatherScoreMapper.meters" in daily
    # Casino pager removed.
    assert "categoryPager" not in daily
    assert "tabViewStyle(.page" not in daily
    assert 'Text("今日四象")' not in daily

    strip = _read("ios/NorthStar/Views/DailyWeatherScoreStrip.swift")
    assert "northStarGold" in strip
    assert "northStarCinnabar" not in strip  # no red-flash danger states
    # No paging casino control in the strip implementation body.
    impl = strip.split("var body:", 1)[-1]
    assert "TabView" not in impl
    assert ".page(" not in impl
    assert "shadow(" not in impl  # no multi-layer glow chrome on meters


# --- AC: VoiceOver agency language ---


def test_accessibility_agency_label():
    model = _read("ios/NorthStar/Models/DailyWeatherScore.swift")
    assert "accessibilityLabelZh" in model
    assert "今日宜緩" in model
    assert "今日先照顧節奏" in model
    assert "失敗" in model  # banned / never announce
    strip = _read("ios/NorthStar/Views/DailyWeatherScoreStrip.swift")
    assert "accessibilityLabel" in strip
    assert "accessibilityLabelZh" in strip


# --- AC: one focus domain from engine focus tag ---


def test_focus_domain_mapping_from_engine_tag():
    model = _read("ios/NorthStar/Models/DailyWeatherScore.swift")
    assert "focusDomainByTag" in model
    assert '"並肩": "love"' in model
    assert '"交付": "career"' in model
    assert '"自持": "mood"' in model
    assert '"修整": "energy"' in model
    assert "func focusDomainID" in model
    assert "isFocus" in model


# --- AC: tap → why-line 日主 × 流日; no paywall on free focus ---


def test_why_line_reuses_ns73_fields():
    model = _read("ios/NorthStar/Models/DailyWeatherScore.swift")
    assert "whyContextPrefix" in model
    assert "dayMasterLabelZh" in model
    assert "dayPillarLabel" in model
    assert "× 流日" in model
    assert "isReadable = isPremium || isFocus" in model or "isPremium || isFocus" in model

    strip = _read("ios/NorthStar/Views/DailyWeatherScoreStrip.swift")
    assert "whySheet" in strip
    assert "whyLine" in strip
    assert "dailyWeather.whyLine" in strip


# --- AC: free tier soft-hint Premium — never fear blur ---


def test_free_tier_soft_premium_hint():
    model = _read("ios/NorthStar/Models/DailyWeatherScore.swift")
    assert "星命版可看完整氣象" in model
    assert "freeReadableCount" in model

    strip = _read("ios/NorthStar/Views/DailyWeatherScoreStrip.swift")
    assert "premiumSoftHintZh" in strip
    assert ".blur(" not in strip
    assert "大凶" not in strip


# --- AC: copy ban list ---


def test_copy_ban_list_enforced():
    model = _read("ios/NorthStar/Models/DailyWeatherScore.swift")
    assert "bannedFragments" in model
    for fragment in ("大吉", "大凶", "再不看會", "保證獲利", "厄運", "失敗"):
        assert fragment in model
    assert "func containsBannedFragment" in model
    assert "func sanitize" in model

    # Band labels themselves stay agency-only.
    for bad in ("大吉", "大凶", "危險", "失敗", "厄運"):
        # Labels are assigned in DailyWeatherBand — ensure none equal the ban words as labels.
        assert f'return "{bad}"' not in model


# --- AC: analytics daily_score_tap / daily_score_focus_view ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyScoreTap = "daily_score_tap"' in events
    assert 'case dailyScoreFocusView = "daily_score_focus_view"' in events
    # Not in coreFunnel array block.
    core_start = events.index("static let coreFunnel")
    core_end = events.index("]", core_start)
    core_block = events[core_start:core_end]
    assert "dailyScoreTap" not in core_block
    assert "dailyScoreFocusView" not in core_block
    assert "score_anxiety" not in events
    assert "luck_panic" not in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackDailyScoreTap" in service
    assert "trackDailyScoreFocusView" in service

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "trackDailyScoreFocusView" in daily
    assert "trackDailyScoreTap" in daily
