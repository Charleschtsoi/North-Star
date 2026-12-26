# Ideas parking lot

Improvements noticed during implementation that are out of story scope.

## NS-151 follow-ups (2026-12-26)
- Offline `NatalBaZiCaster` / `FourPillarsCalculator` still treat profile Y/M/D as civil solar and ignore `calendarKind` / `isLeapMonth` — online `POST /charts/generate` is correct. Consider a thin offline lunar→solar via `LunarCalendarTable` when an offline-parity story lands.
- Profile `BirthDataEditorView` still lacks 西曆/農曆 + 閏月 edit UI (onboarding now has why-first); share `OnboardingCalendarWhy` + leap picker when a Profile edit story expands files.

## NS-58 follow-ups (2026-10-05)
- Wire `POST /api/v1/ai/ziwei/strategy` (Notion technical task) — backlog `files` for NS-58 only allowed the agent module + tests; HTTP schema/router/iOS client still needed.
- Optional: live LLM path behind the same prompt (composer is deterministic for CI today).

## NS-57 follow-ups (2026-10-04)
- Pydantic ZWDS chart schema (Notion technical task) — backlog `files` only allowed `stars.py` + tests; dataclass JSON contract ships in-module. Add `app/models/schemas/ziwei.py` when an API wire story expands the files list.
- Optionally wire `serialize_ziwei_chart` / chart generate path to call `distribute_stars` so misc 雜曜 appear in live API payloads (today chart.py remains MVP majors+輔煞).

## NS-55 follow-ups (2026-10-02)
- Wire `POST /api/v1/ai/bazi/interpret` (Notion technical task) — backlog `files` for NS-55 only allowed the agent module + tests; HTTP schema/router/iOS client still needed.
- Optional: live LLM path behind the same prompt (composer is deterministic for CI today).

## Chores noticed 2026-08-28 (NS-20 run)
- `tests/test_onboarding_ns22.py` still asserts `totalSteps = 6` but OnboardingView is `7` after NS-23 定盤 step — one-line test update.

## Engagement / retention (seeded to Notion 2026-08-07)

Positive habit-loop stories live on the Development Stories board as **NS-60…NS-67** (morning ritual, ethical push, widgets, identity greeting, micro-lessons, kind re-engagement, evening wind-down, 合盤 prompts). Automation prompt: `.cursor/automations/engagement-research-writer.prompt.md`.

- Local `docker compose` profile for full API + Postgres + Redis one-shot (`make up`)
- Terraform remote state (S3 + DynamoDB lock) once AWS account is provisioned
- GitHub Actions OIDC → AWS deploy workflow (apply staging after merge)
- Align `config/env.dev.example` DATABASE_URL with `infra/docker-compose.yml` credentials (beichen_dev_only / db `beichen`)
- ECS one-shot migrate task definition that runs `alembic upgrade head` before new API tasks receive traffic
- Alex Bazi mock JSON day pillar 丙午 vs engine/sxtwl 乙未 (1992-07-18): parked as product narrative; NS-09 golden fixtures use 乙未 — consider updating the Alex Notion mock JSON in a future docs pass (not an engine bug)

## NS-28 follow-ups (2026-09-01)
- NS-11 should absorb `DayunEngine` with golden tests vs reference 起運 ages; UI currently uses deterministic classical 順/逆 + days/3.
- Optional: animate pillar flip on first 八字 reveal (Spec §4.1 Motion) — out of NS-28 scope.

