"""NS-22 acceptance smoke — onboarding birth-data capture sources."""

from __future__ import annotations

from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
IOS = REPO / "ios" / "NorthStar"
ONBOARDING = IOS / "Views" / "OnboardingView.swift"
SHICHEN = IOS / "Onboarding" / "Shichen.swift"
CITY = IOS / "Models" / "BirthCity.swift"
PROFILE = IOS / "Models" / "LocalUserProfile.swift"
TESTS = REPO / "ios" / "NorthStarTests" / "OnboardingTests.swift"


def _read(path: Path) -> str:
    assert path.is_file(), f"missing {path}"
    return path.read_text(encoding="utf-8")


def test_splash_welcome_birth_data_screens() -> None:
    text = _read(ONBOARDING)
    assert "splashStep" in text
    assert "BrandMark" in text
    assert "welcomeStep" in text
    assert "genderStep" in text
    assert "birthDateStep" in text
    assert "birthTimeStep" in text
    assert "cityStep" in text
    assert "dingpanStep" in text
    # NS-24 reveal + NS-136 dual-lens + NS-92 climax (Splash…定盤 + 3 beats = 10).
    assert "totalSteps = 11" in text
    assert "DualChartRevealView" in text
    assert "revealStep" in text
    assert "dualLensStep" in text
    assert "climaxStep" in text


def test_app_icon_is_1024_rgb_png() -> None:
    import struct

    icon = IOS / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
    data = icon.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    width, height = struct.unpack(">II", data[16:24])
    assert (width, height) == (1024, 1024)
    assert data[25] == 2  # RGB, no alpha — App Store requirement
    mark = _read(IOS / "Design" / "BrandMark.swift")
    assert "struct BrandMark" in mark
    assert "struct PolarStar" in mark


def test_solar_lunar_toggle_and_year_range() -> None:
    onboarding = _read(ONBOARDING)
    shichen = _read(SHICHEN)
    assert "西曆" in shichen or "西曆" in onboarding
    assert "農曆" in shichen or "農曆" in onboarding
    assert "BirthCalendarKind" in onboarding
    assert "minYear = 1900" in shichen
    assert "maxYear = 2100" in shichen
    assert "solarDateRange" in onboarding or "1900" in onboarding


def test_shichen_visual_selector_exact_optional() -> None:
    onboarding = _read(ONBOARDING)
    shichen = _read(SHICHEN)
    assert "Shichen.all" in onboarding
    assert 'branchZh: "子"' in shichen
    # NS-108 — three-way precision control still includes optional exact clock.
    assert "timePrecision" in onboarding
    assert "BirthTimePrecisionKind" in onboarding
    assert "確切" in shichen or "確切" in onboarding
    assert "LazyVGrid" in onboarding


def test_birth_city_search_lat_lng() -> None:
    city = _read(CITY)
    onboarding = _read(ONBOARDING)
    field = _read(IOS / "Views" / "CitySearchField.swift")
    why = _read(IOS / "Models" / "OnboardingCityWhy.swift")
    assert "static func search" in city
    assert "latitude" in city and "longitude" in city
    assert "cityQuery" in onboarding
    assert "CitySearchField" in onboarding
    assert "BirthCity.search" in field
    assert "搜尋城市" in why or "搜尋城市" in field


def test_gender_required() -> None:
    onboarding = _read(ONBOARDING)
    shichen = _read(SHICHEN)
    why = _read(IOS / "Models" / "OnboardingGenderWhy.swift")
    assert "isGenderSelected" in shichen
    assert 'gender = ""' in onboarding
    # NS-123 — kind why-first hint lives on OnboardingGenderWhy.
    assert "OnboardingGenderWhy" in onboarding
    assert "validationHintZh" in why
    assert "請先擇一" in why


def test_dark_theme_one_focus_per_screen() -> None:
    onboarding = _read(ONBOARDING)
    assert ".preferredColorScheme(.dark)" in onboarding
    assert "one focus" in onboarding.lower() or "Splash → Welcome" in onboarding or "guided birth-data" in onboarding.lower()


def test_unit_tests_cover_acceptance() -> None:
    tests = _read(TESTS)
    for needle in (
        "testShichenTwelveBranchesOrdered",
        "testYearRange1900To2100",
        "testGenderRequired",
        "testBirthCitySearchByZhAndEn",
        "testCalendarKindLabelsTraditionalChinese",
        "testExactTimeOptionalPrecisionKinds",
        "testPolarStarIsClosedFourPointMark",
    ):
        assert needle in tests


def test_profile_persists_calendar_and_precision() -> None:
    profile = _read(PROFILE)
    assert "calendarKind" in profile
    assert "isLeapMonth" in profile
    assert "birthTimePrecision" in profile
