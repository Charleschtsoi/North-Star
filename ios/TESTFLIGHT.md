# NorthStar → TestFlight

Internal beta upload for `app.beichen.ios` via **Fastlane** + **GitHub Actions** (`TestFlight` workflow).

This Linux/cloud agent cannot archive or upload (needs macOS + Xcode + Apple credentials). Use a Mac locally or run the workflow after secrets are configured.

## Owner prerequisites (one-time)

1. **Apple Developer Program** membership (paid).
2. Note your **Team ID** (Developer → Membership).
3. In [App Store Connect](https://appstoreconnect.apple.com):
   - Create app **NorthStar** if missing (ASC display name; bundle may still be `app.beichen.ios`).
   - Bundle ID: `app.beichen.ios` (register under Certificates, Identifiers & Profiles first).
   - Primary language: Traditional Chinese (or English).
   - SKU: e.g. `northstar-ios`.
4. Create an **App Store Connect API key** (Users and Access → Integrations → App Store Connect API):
   - Role: **App Manager** (or Admin).
   - Download the `.p8` once; keep Key ID + Issuer ID.
5. On a Mac, open Xcode once with this Apple ID so automatic signing can create the Distribution cert / App Store profile for the team (CI uses `-allowProvisioningUpdates` with the API key).

## Secrets

### Always required (upload auth)

Repo → Settings → Secrets and variables → Actions (or export locally):

| Secret | Value |
| --- | --- |
| `BEICHEN_DEVELOPMENT_TEAM` | 10-char Team ID |
| `APP_STORE_CONNECT_API_KEY_ID` | Key ID |
| `APP_STORE_CONNECT_API_ISSUER_ID` | Issuer UUID |
| `APP_STORE_CONNECT_API_KEY_CONTENT` | Full `.p8` PEM text (including `BEGIN`/`END` lines) |
| `APP_STORE_CONNECT_API_KEY_IS_BASE64` | Optional; set `true` if you stored the key base64-encoded |

### Code signing on CI (pick one)

GitHub-hosted macOS runners do **not** have your Distribution certificate. For Actions uploads, add **either**:

**A. Fastlane Match** (preferred long-term)

| Secret | Value |
| --- | --- |
| `MATCH_GIT_URL` | Private git repo URL that stores certs/profiles |
| `MATCH_PASSWORD` | Match encryption passphrase |
| `MATCH_READONLY` | `true` on CI (default in lane unless set `false`) |

**B. Exported `.p12` + profile**

| Secret | Value |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | `base64 -i Certificates.p12` |
| `BUILD_CERTIFICATE_PASSWORD` | P12 password |
| `BUILD_PROVISION_PROFILE_BASE64` | `base64 -i *.mobileprovision` |
| `BUILD_PROVISION_PROFILE_NAME` | Profile name as shown in Apple Developer portal |

Until one of those is set, use **local Mac** upload (automatic signing via Xcode login).

## Run upload

### Option A — Local Mac (fastest first build)

```bash
cd ~/Developer/North-Star
git fetch origin && git checkout main && git pull origin main

cd ios
cp -n Config/Local.xcconfig.example Config/Local.xcconfig
# edit Local.xcconfig → BEICHEN_DEVELOPMENT_TEAM=BKJ456P59V (if needed)

export BEICHEN_DEVELOPMENT_TEAM=BKJ456P59V
export APP_STORE_CONNECT_API_KEY_ID=KR4MQ2XVQW
export APP_STORE_CONNECT_API_ISSUER_ID=1db5c36d-0f63-4200-bff9-d6e28c05580e
export APP_STORE_CONNECT_API_KEY_CONTENT="$(cat ~/Downloads/AuthKey_KR4MQ2XVQW.p8)"

brew install xcodegen
bundle install
chmod +x scripts/push_testflight_0_6_0.sh scripts/beta_testflight.sh
./scripts/generate_project.sh
./scripts/push_testflight_0_6_0.sh
# Staging build:
# bundle exec fastlane beta configuration:Staging scheme:NorthStar-Staging
```

Xcode must be signed into the Apple team once so Automatic Signing can create the Distribution cert + App Store profile.

### Option B — GitHub Actions

1. Add the secrets above (including Match **or** `.p12` signing).
2. Actions → **TestFlight** → **Run workflow**.
3. Pick `Release` (prod API) or `Staging` (staging API).
4. Check App Store Connect → TestFlight → Internal Testing.

Or push a tag: `git tag ios-beta-0.1.0 && git push origin ios-beta-0.1.0`.

## Internal beta checklist (NS-51)

Full acceptance checklist: [`docs/store/testflight_beta_checklist.md`](../docs/store/testflight_beta_checklist.md).

- [ ] App record exists in App Store Connect (`app.beichen.ios`)
- [ ] GitHub secrets above are set
- [ ] First archive succeeds (icon + encryption export compliance included)
- [ ] Build appears under TestFlight → iOS builds
- [ ] Add yourself (and testers) to an **Internal Testing** group
- [ ] Install via TestFlight app; confirm environment (`Release` → `api.northstar.app`, `Staging` → staging)
- [ ] Privacy policy URL live: `https://northstar.app/privacy` ([`docs/store/privacy_policy.md`](../docs/store/privacy_policy.md))
- [ ] Store listing uses [`docs/store/listing_copy.json`](../docs/store/listing_copy.json) — avoids 算命/占卜; self-discovery / wellness framing
- [ ] App Privacy labels: Birth Date = App Functionality; Tracking = No ([`docs/store/app_privacy_nutrition_labels.json`](../docs/store/app_privacy_nutrition_labels.json))
- [ ] Screenshots follow dark premium UI ([`docs/store/screenshot_checklist.md`](../docs/store/screenshot_checklist.md))

## Current product note

Marketing version **0.6.0** (build **7**, or the next App Store Connect build number if a higher one already exists) — what to verify in TestFlight. Fastlane’s `beta` lane sets `CFBundleVersion` to latest TestFlight build + 1 at upload time.

- Five tabs: **命盤 / 每日 / 合盤 / 探索 / 我的**
- Splash → Welcome → birth data onboarding (西曆/農曆, 十二時辰, city search)
- Home-screen icon is **北辰 Polaris** (gold four-point star + cinnabar ring on ink void)
- **命盤**: 八字 / 紫微 toggle, interactive 四柱, 12-palace grid, 四化 overlay, 大限 timeline
- **每日**: offline 流日 after onboarding; no fear-based 災煞 chips (喪門／血刃 etc.)
- **合盤**: add one friend + dual compatibility (needs API)
- **探索**: conversational Q&A (chart-grounded) + 命理學堂 glossary
- Share: IG Stories card from a chosen line (no birth date / city on the card)
- **我的**: Sign in with Apple, logout, 四化派別 (中州派 / 三合派 / 自訂), 星命版 StoreKit ($7.99/mo)
- Splash / home label / push title show **NorthStar** / 北辰
- Optional dual-chart sync when API reachable (`northstar-api.fly.dev`)

Previous **0.5.1** (build 6) — onboarding + 北辰 icon + natal life brief.  
Previous **0.5.0** — natal life brief + dual sync polish.  
Previous **0.4.0** — offline 八字 daily only.  
Previous **0.3.0** — Co-Star × 水墨 shell (tabs + offline ritual).

Optional API (full dual chart):

1. `cd backend && ./scripts/fly_deploy.sh` (or `./scripts/run_api.sh` locally)
2. Confirm `API_BASE_URL` in `ios/Config/Release.xcconfig` → `https://northstar-api.fly.dev`
3. Re-run `./scripts/push_testflight_0_6_0.sh`

App Store **public production** still needs owner-captured screenshots (see `docs/store/screenshot_checklist.md`), ASC listing paste from `docs/store/listing_copy.json`, Privacy Policy host at `https://northstar.app/privacy`, and App Review.

## Troubleshooting archive

`ProcessInfoPlistFile` fails if `Info.plist` expands an empty build setting. `MIXPANEL_TOKEN` stays defined as `unset` in `Config/Shared.xcconfig` (the app treats that as no analytics token). The plist has no XML comments.

Release and Staging archives use `NorthStarRelease.entitlements` (`aps-environment = production`). Debug keeps `development`. If signing then says Push is missing, enable **Push Notifications** on App ID `app.beichen.ios`.

If the next archive still stops on signing, the App ID `app.beichen.ios` needs the **Push Notifications** capability (Certificates, Identifiers & Profiles). The upload script passes your App Store Connect API key to `xcodebuild -allowProvisioningUpdates` so Xcode can refresh that profile.

To see the real `xcodebuild` line (the fastlane summary hides it):

```bash
grep -E "error:|Provisioning profile|aps-environment" ~/Library/Logs/gym/NorthStar-NorthStar.log | tail -40
```

## Troubleshooting upload

### `NSURLErrorDomain Code=-1005` / “The network connection was lost”

Build/signing usually succeeded; App Store Connect dropped mid-upload. Prefer **retry IPA only** (no rebuild):

```bash
cd ~/Developer/North-Star && git pull origin main
cd ios
# if build/NorthStar.ipa still exists from the failed run:
./scripts/retry_testflight_upload.sh
```

If the IPA was cleaned up, re-run the full push (auto-retries upload up to 4×):

```bash
./scripts/push_testflight_0_6_0.sh
```

Tips: stable Wi‑Fi (avoid flaky VPN), close other large uploads, wait ~1 minute between retries. Fastlane “update available” notices are unrelated noise.
