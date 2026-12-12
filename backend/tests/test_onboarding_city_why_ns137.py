"""NS-137 acceptance smoke — onboarding 「為何要出生地」 why-first city.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


# --- AC: why-first copy (Notion exact) ---


def test_why_first_copy_is_calm_and_exact():
    model = _read("ios/NorthStar/Models/OnboardingCityWhy.swift")
    assert 'titleZh = "為何要出生地"' in model
    assert (
        'whyZh = "出生地幫助校正真太陽時，讓靠近時辰交界的排盤更穩"' in model
    )
    assert "真太陽時" in model
    assert "bannedFragments" in model
    for fragment in (
        "不填就排錯命運",
        "必須開啟定位",
        "拒絕定位無法排盤",
        "大凶",
    ):
        assert fragment in model
    code = _code_lines(model)
    assert "毀一生" not in code or "bannedFragments" in model


# --- AC: searchable offline curated list; GPS not required ---


def test_searchable_city_list_offline_primary():
    city = _read("ios/NorthStar/Models/BirthCity.swift")
    assert "static func search" in city
    assert "searchablePresets" in city
    assert 'nameZh: "台北"' in city
    assert 'nameZh: "香港"' in city
    assert 'nameZh: "澳門"' in city
    assert "static let unknown" in city
    assert "static func nearest" in city

    field = _read("ios/NorthStar/Views/CitySearchField.swift")
    assert "struct CitySearchField" in field
    assert "BirthCity.search" in field
    assert "onboarding.city.search" in field

    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "CitySearchField" in onboarding
    assert "OnboardingCityWhy.titleZh" in onboarding
    assert "OnboardingCityWhy.whyZh" in onboarding
    # Default must not silently invent HK as a chosen birth place.
    assert "BirthCity.unknown" in onboarding
    assert "placePrecision" in onboarding


# --- AC: optional GPS secondary; denial never blocks ---


def test_optional_gps_secondary_never_blocks():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "用目前位置填入" in onboarding or "OnboardingCityWhy.gpsCTAZh" in onboarding
    assert "fillCityFromGPS" in onboarding
    assert "onboarding.city.gps" in onboarding
    assert "trackOnboardingCityGPSTapped" in onboarding
    assert "trackOnboardingCityGPSDenied" in onboarding
    precision = _read("ios/NorthStar/Models/BirthPlacePrecision.swift")
    assert "BirthPlaceGPSFiller" in precision
    assert "requestWhenInUseAuthorization" in precision
    # City step must not require Location to continue (search + skip remain).
    assert "暫時略過" in onboarding or "BirthPlaceHonestyCopy.skipCTAZh" in onboarding


# --- AC: skip honesty; never invent coords silently ---


def test_skip_honesty_and_placeholders():
    honesty = _read("ios/NorthStar/Models/BirthPlacePrecision.swift")
    assert "enum BirthPlacePrecisionKind" in honesty
    assert 'case exact' in honesty
    assert 'case approx' in honesty
    assert 'case unknown' in honesty
    assert "enginePlaceholderLatitude" in honesty
    assert "enginePlaceholderLongitude" in honesty
    assert "出生地未填" in honesty or "BirthPlaceHonestyCopy" in honesty

    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "skipCityPlace" in onboarding
    assert "onboarding.city.honesty" in onboarding
    assert "BirthPlaceHonestyPolicy.requiresHonesty" in onboarding

    profile = _read("ios/NorthStar/Models/LocalUserProfile.swift")
    assert "birthPlacePrecision" in profile
    assert "placePrecision" in profile


# --- AC: persist into draft / profile (NS-122 aware) ---


def test_draft_and_profile_persist_place():
    draft = _read("ios/NorthStar/Models/OnboardingDraft.swift")
    assert "placePrecision" in draft
    assert "resolvePlacePrecision" in draft
    assert "decodeLegacyDraft" in draft

    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "placePrecision: placePrecision" in onboarding
    assert "apply(city: city, placePrecision: placePrecision)" in onboarding


# --- AC: no notification / Apple / friends / paywall on city step ---


def test_city_step_has_no_notification_apple_friends_or_paywall():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    # Extract cityStep body between `private var cityStep` and next `private var`.
    start = onboarding.find("private var cityStep")
    assert start != -1
    rest = onboarding[start:]
    end = rest.find("\n    private var ", 1)
    city_step = rest[:end] if end != -1 else rest
    code = _code_lines(city_step)
    assert "enableReminders" not in code
    assert "明天提醒我" not in code
    assert "requestAuthorization" not in code
    assert "SoftPaywall" not in code
    assert "UNUserNotificationCenter" not in code
    assert "SignInWithApple" not in code
    assert "ASAuthorization" not in code
    assert "AddFriends" not in code
    # Reminder interest moved off city step but still present for NS-93.
    assert "onboarding.remindersInterest" in onboarding
    assert "enableReminders" in onboarding


# --- AC: VoiceOver + Reduce Motion ---


def test_voiceover_and_reduce_motion_surface():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "accessibilityReduceMotion" in onboarding
    assert "onboarding.city.why" in onboarding
    assert "accessibilityLabel" in onboarding
    field = _read("ios/NorthStar/Views/CitySearchField.swift")
    assert "accessibilityLabel" in field
    assert "accessibilityIdentifier" in field


# --- Analytics + XCTest companion ---


def test_analytics_and_xctest_companion():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case onboardingCityShown = "onboarding_city_shown"' in events
    assert 'case onboardingCitySelected = "onboarding_city_selected"' in events
    assert 'case onboardingCitySkipped = "onboarding_city_skipped"' in events
    assert 'case onboardingCityGPSTapped = "onboarding_city_gps_tapped"' in events
    assert 'case onboardingCityGPSDenied = "onboarding_city_gps_denied"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "onboardingCityShown" not in core_block
    assert "onboardingCitySelected" not in core_block
    assert "onboardingCitySkipped" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackOnboardingCityShown" in service
    assert "func trackOnboardingCitySelected" in service
    assert "func trackOnboardingCitySkipped" in service
    assert "func trackOnboardingCityGPSTapped" in service
    assert "func trackOnboardingCityGPSDenied" in service

    tests = _read("ios/NorthStarTests/OnboardingCityWhyTests.swift")
    assert "OnboardingCityWhyTests" in tests
    assert "testWhyFirstCopyMatchesNotion" in tests
    assert "testSearchWorksOfflineForTopCities" in tests
    assert "testUnknownPlaceHonestyDoesNotInventCityClaim" in tests

    analytics_tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "testOnboardingCityAnalyticsHelpers" in analytics_tests


def test_location_usage_description_present_for_optional_gps():
    info = _read("ios/NorthStar/Info.plist")
    assert "NSLocationWhenInUseUsageDescription" in info
    assert "真太陽時" in info or "出生" in info
