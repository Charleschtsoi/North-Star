# NS-93 — Defer friends & strip mid-flow OS permission

## Intent

Keep onboarding’s critical path as:

`birth → 定盤 → dual reveal → climax → 今日指引`

without burning iOS’s one-shot notification Allow dialog or forcing Add Friends.

## NS-34 timing AC — superseded

NS-34 originally said “Opt-in requested during onboarding.” That **timing** AC is obsolete.

| Concern | Owner after NS-93 |
| --- | --- |
| In-app interest during onboarding (toggle / 「明天提醒我」) | Onboarding city step — **no** `requestAuthorization` |
| Soft-ask UI after first 每日 value | **NS-86** `NotificationPermissionCoordinator` + `NotificationSoftAskSheet` |
| OS `UNUserNotificationCenter.requestAuthorization` | **Only** NS-86 soft-ask Allow (or intentional Profile recovery) |
| APNs channel / dispatch / copy | NS-34 (unchanged) |
| Cadence / quiet hours after grant | NS-61 |

Builders must **not** reintroduce mid-onboarding OS dialogs to “satisfy” the old NS-34 wording.

## Friends

- Optional `OnboardingFriendsTeaserSheet` only (secondary climax path).
- Primary climax 「看今日指引」 skips friends entirely.
- Copy: invitational 「有空再邀請」 — never FOMO 「朋友都在等你」.
- Contacts: never auto-requested in onboarding (NS-90 opt-in later).

## Analytics (outside NS-50 `coreFunnel`)

| Event | When |
| --- | --- |
| `onboarding_friends_skipped` | Primary Daily exit, or teaser 「有空再邀請」 / dismiss |
| `onboarding_friends_started` | Teaser 「邀請好友」 (still no contacts prompt) |
| `onboarding_os_permission_blocked` | Onboarding finish completed without calling `requestAuthorization` (QA expects this once per cold install) |

## QA checklist — cold install → still `notDetermined`

1. Delete app / wipe data; cold install build under test.
2. Complete onboarding through climax (primary or secondary).
3. Confirm **no** system notification permission dialog appeared at any onboarding screen (including post-reveal / friends teaser).
4. In Xcode / Console or a debug Settings dump, `UNAuthorizationStatus` is still **`notDetermined`**.
5. Analytics: `onboarding_os_permission_blocked` fired; `os_permission_granted` / `os_permission_denied` **not** fired from onboarding.
6. Open 每日 once (first value) — NS-86 soft-ask may appear; OS dialog only after soft-ask Allow.
7. Friends: primary path never required an invite; if teaser shown, 「有空再邀請」 completes without contacts access.
