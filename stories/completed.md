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
