"""NS-51 acceptance smoke — Store listing & compliance (wellness framing).

Verifies listing copy, privacy policy, App Privacy nutrition labels,
screenshot + TestFlight checklists, and iOS Brand / PrivacyInfo wiring.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STORE = ROOT / "docs" / "store"

BANNED = ["算命", "占卜", "fortune-telling", "fortune telling"]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Listing copy avoids 算命/占卜; personality/insights framing ---


def test_listing_copy_json_exists_and_framed_as_wellness():
    path = STORE / "listing_copy.json"
    assert path.is_file()
    data = json.loads(path.read_text(encoding="utf-8"))
    assert data["story_id"] == "NS-51"
    zh = data["description"]["zh_Hant"]
    en = data["description"]["en"]
    blob = "\n".join(
        [
            zh,
            en,
            data["subtitle"]["zh_Hant"],
            data["subtitle"]["en"],
            data["promotional_text"]["zh_Hant"],
            data["promotional_text"]["en"],
        ]
    )
    for term in BANNED:
        assert term not in blob, f"banned term in listing: {term}"
    assert "自我探索" in zh or "性格" in zh
    assert "self-discovery" in en.lower() or "personality" in en.lower()
    assert "wellness" in en.lower() or "insight" in en.lower()
    assert data["privacy_policy_url"] == "https://northstar.app/privacy"


def test_listing_keywords_avoid_banned_terms():
    data = json.loads((STORE / "listing_copy.json").read_text(encoding="utf-8"))
    keywords = data["keywords"]["zh_Hant"] + "," + data["keywords"]["en"]
    for term in BANNED:
        assert term not in keywords


# --- AC: Privacy policy + birth data use documented ---


def test_privacy_policy_documents_birth_data_use():
    text = _read("docs/store/privacy_policy.md")
    assert "https://northstar.app/privacy" in text
    assert "出生" in text
    assert "八字" in text and "紫微" in text
    # never sold / not shared with advertisers
    assert "不會出售" in text or "Never sell" in text
    assert "廣告商" in text or "advertisers" in text.lower()
    assert "只用於" in text or "only to compute" in text.lower()


def test_privacy_policy_states_never_sold_and_not_shared():
    text = _read("docs/store/privacy_policy.md")
    assert re.search(r"不會出售|Never sell", text)
    assert re.search(r"不會.*分享.*廣告|Do not share.*advertisers", text, re.I | re.S)


# --- AC: App Privacy Nutrition Labels ---


def test_nutrition_labels_birth_date_app_functionality_tracking_no():
    path = STORE / "app_privacy_nutrition_labels.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    labels = data["apple_privacy_nutrition_labels"]
    assert labels["tracking"] is False
    asserts = labels["required_assertions"]
    assert asserts["birth_date_purpose"] == "App Functionality"
    assert asserts["tracking"] == "No"
    assert asserts["birth_data_never_sold"] is True
    assert asserts["birth_data_not_shared_with_advertisers"] is True
    assert asserts["birth_data_only_for_bazi_ziwei_guidance"] is True
    # Birth Date appears as App Functionality purpose
    found_birth = False
    for entry in labels["data_not_linked_to_you"]:
        if entry.get("label_display_name") == "Birth Date":
            assert "App Functionality" in entry["purposes"]
            found_birth = True
    assert found_birth


def test_privacyinfo_xcprivacy_manifest():
    xml = _read("ios/NorthStar/PrivacyInfo.xcprivacy")
    assert "<key>NSPrivacyTracking</key>" in xml
    assert "<false/>" in xml
    assert "NSPrivacyCollectedDataTypePurposeAppFunctionality" in xml
    assert "NSPrivacyCollectedDataTypeOtherUserContent" in xml  # birth / chart content
    assert "NSPrivacyTrackingDomains" in xml


# --- AC: Screenshots match dark premium UI ---


def test_screenshot_checklist_requires_dark_premium():
    text = _read("docs/store/screenshot_checklist.md")
    assert "dark" in text.lower() or "墨黑" in text
    assert "#1A1A1A" in text or "水墨" in text
    assert "算命" in text  # banned term called out
    assert (STORE / "screenshots").is_dir()


# --- AC: TestFlight / internal beta checklist ---


def test_testflight_checklists_present():
    store_tf = _read("docs/store/testflight_beta_checklist.md")
    ios_tf = _read("ios/TESTFLIGHT.md")
    for blob in (store_tf, ios_tf):
        assert "Privacy" in blob or "隱私" in blob
        assert "算命" in blob or "wellness" in blob.lower()
        assert "Internal Testing" in blob or "內部" in blob
    assert "https://northstar.app/privacy" in store_tf
    assert "listing_copy.json" in ios_tf


# --- Brand / Profile wiring ---


def test_brand_exposes_privacy_policy_url():
    src = _read("ios/NorthStar/Design/Brand.swift")
    assert 'privacyPolicyURL = URL(string: "https://northstar.app/privacy")' in src
    assert "privacyPolicyLinkZh" in src
    assert "非占卜服務" in src
    assert "不會出售" in src


def test_profile_links_privacy_policy():
    src = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "Brand.privacyPolicyURL" in src
    assert "Brand.privacyPolicyLinkZh" in src
    assert "Link(" in src
