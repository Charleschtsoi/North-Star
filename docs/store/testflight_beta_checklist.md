# NS-51 — TestFlight / internal beta checklist

Canonical ops steps remain in [`ios/TESTFLIGHT.md`](../../ios/TESTFLIGHT.md). This page is the **NS-51 acceptance** checklist for store compliance readiness.

## Before first internal build

- [ ] App record exists in App Store Connect (`app.beichen.ios`)
- [ ] Privacy Policy URL set: `https://northstar.app/privacy` (content in `docs/store/privacy_policy.md`)
- [ ] Listing draft uses `docs/store/listing_copy.json` (no 算命/占卜)
- [ ] App Privacy answers match `docs/store/app_privacy_nutrition_labels.json` (Birth Date = App Functionality; Tracking = No)
- [ ] `PrivacyInfo.xcprivacy` present in app target
- [ ] GitHub Actions secrets **or** local Mac signing ready (see TESTFLIGHT.md)

## Upload & install

- [ ] Archive succeeds (encryption export compliance: `ITSAppUsesNonExemptEncryption=false`)
- [ ] Build appears under TestFlight → iOS builds
- [ ] Internal Testing group includes owner + testers
- [ ] Install via TestFlight; confirm env (`Release` → prod API, `Staging` → staging)

## Smoke on device (marketing 0.6.0 / build 7+)

- [ ] Splash → onboarding → five tabs (命盤 / 每日 / 合盤 / 探索 / 我的)
- [ ] 命盤: 八字 / 紫微 toggle, palace grid, 四化 overlay
- [ ] 探索: Q&A answer cites chart facts; 命理學堂 opens a glossary entry
- [ ] Profile shows privacy promise, Privacy Policy link, 四化派別, 星命版
- [ ] Dark UI default; no fear-based copy on Daily
- [ ] Optional dual-chart sync when API reachable

## External testing / App Review gate

- [ ] Screenshots uploaded per `screenshot_checklist.md`
- [ ] Review notes state wellness / self-discovery framing (not fortune-telling)
- [ ] Support URL live
