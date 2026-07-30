# Completed stories

## NS-01: Scaffold iOS (SwiftUI) + FastAPI backend
- Completed: 2026-07-28
- Branch: cursor/ns-01-scaffold-4be2 → merged to main (PR #1)
- Files: ios/**, backend/**, config/**, .github/workflows/ci.yml, README.md
- Notes: XcodeGen SwiftUI app (iOS 17+), FastAPI `/health`, shared env pattern, CI for API tests + Swift smoke.

## NS-02: Provision AWS infra (ECS, Postgres, Redis, S3)
- Completed: 2026-07-30
- Branch: feat/NS-02 → merged to main
- Files: infra/docker-compose.yml, infra/terraform/**, backend/Dockerfile, backend/app/observability.py, backend/tests/test_infra_ns02.py, config/env.staging.example, stories/**, README.md, .gitignore
- Notes: Staging IaC in ap-southeast-1 (Postgres 16, Redis 7, ECS Fargate, S3+CloudFront, Secrets Manager, CloudWatch/Datadog/Sentry hooks). Local docker-compose data plane. Secrets not committed. 22 pytest tests green.

## NS-03: Define core DB schema (users, charts, readings, friendships)
- Completed: 2026-07-30
- Branch: feat/NS-03 → merged to main (PR #2)
- Files: backend/app/models/**, backend/alembic/**, backend/alembic.ini, backend/tests/test_schema.py, backend/requirements.txt, backend/Dockerfile
- Notes: SQLAlchemy models + Alembic revision `20260730_ns03`. JSONB dual 八字/紫微 `chart_json`, birth precision enum, indexes on user_id + reading_date. Staging apply documented; 21 schema tests + full suite 43 green.

## NS-05: Lunar converter — Gregorian ↔ 農曆 + leap months
- Completed: 2026-07-30
- Branch: feat/NS-05 → merged to main (PR #3)
- Files: backend/engine/calendar/lunar.py, backend/engine/tests/test_lunar.py, backend/engine/__init__.py, backend/engine/calendar/__init__.py, backend/requirements.txt, backend/requirements-dev.txt, backend/pytest.ini
- Notes: Shared 農曆 module via 壽星天文曆 (`sxtwl`); 閏月 + round-trip 1900–2100; cross-validated vs sxtwl + zhdate. 45 lunar tests; full suite 88 green.
