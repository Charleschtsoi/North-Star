# NorthStar

Traditional Chinese astrology app — **八字 + 紫微** dual core.  
iOS-first with **SwiftUI**, backend **FastAPI**.

**Brand:** user-facing name is always **NorthStar** (not BeiChen / BěiChén).  
Technical IDs may still say `beichen` (bundle id, Fly app) until a later migration.

> Story **NS-01**: monorepo scaffold (this PR).

## Repository layout

```text
├── ios/                 # SwiftUI app (XcodeGen → NorthStar.xcodeproj)
├── backend/             # FastAPI API (+ Dockerfile for Fly.io / later ECS)
├── infra/               # docker-compose (Postgres 16 / Redis 7) + Terraform staging
├── config/              # Shared env templates (dev / staging / prod)
├── stories/             # Automation backlog / tracker (synced from Notion)
└── .github/workflows/   # CI
```

## Local data plane (Postgres 16 + Redis 7)

```bash
docker compose -f infra/docker-compose.yml up -d
```

## API host — Fly.io (recommended while traffic is low)

Stateless chart API for optional dual-chart sync. Daily 八字 stays on-device.

```bash
cd backend
# once: fly auth login && fly apps create northstar-api
./scripts/fly_deploy.sh
# docs: backend/FLY.md
```

Default app: `northstar-api` in region `sin`, scale-to-zero. No separate GitHub repo — deploy this monorepo’s `backend/`.

## Staging AWS (Terraform, ap-southeast-1) — defer until scale

Infrastructure-as-code under `infra/terraform/staging` provisions:

- VPC + ECS Fargate service for FastAPI
- RDS PostgreSQL **16** + ElastiCache Redis **7**
- S3 + CloudFront for share assets
- Secrets Manager (no secrets in git)
- CloudWatch logs/alarms + Datadog/Sentry env hooks

```bash
cd infra/terraform/staging
terraform init
terraform plan -var="api_image=<ecr-uri>"
# terraform apply  # requires AWS credentials for the NorthStar Apple/AWS account
```

## Prerequisites

| Area | Tooling |
| --- | --- |
| Backend | Python 3.12+, pip |
| iOS | macOS + Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) |

**Deployment target:** iOS **17+** (SwiftData requires 17; Product Spec said 16+).

## Backend (FastAPI)

```bash
# from repo root
cp config/env.dev.example config/env.dev   # optional local overrides
chmod +x backend/scripts/run_dev.sh
./backend/scripts/run_dev.sh
```

API listens on `http://127.0.0.1:8000`.

```bash
curl http://127.0.0.1:8000/health
# {"status":"ok","service":"NorthStar","env":"dev",...}
```

### Tests

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt -r requirements-dev.txt
APP_ENV=dev pytest -q
```

## iOS (SwiftUI)

```bash
cd ios
chmod +x scripts/generate_project.sh
./scripts/generate_project.sh
open NorthStar.xcodeproj
```

1. Select the **NorthStar** scheme, an iPhone simulator (iOS 17+).
2. Ensure the API is running locally.
3. Run (⌘R). The home screen calls `GET /health`.

Simulator → localhost works via `http://127.0.0.1:8000` (Info.plist allows local networking).

### Usable vertical slice (NS-20 + onboarding + dual chart)

Engines through NS-17 are wired into:

```bash
# API (from repo root)
cd backend && ./scripts/run_api.sh
curl -s http://127.0.0.1:8000/health
# POST /charts/generate → 八字 + 紫微 JSON
```

iOS flow: birth onboarding → identity card → 八字 / 紫微 toggle. Requires a reachable API (`API_BASE_URL` in `ios/Config/*.xcconfig`). `api.northstar.app` is not live until AWS prod is applied.

### TestFlight

Internal beta upload is automated with Fastlane + the **TestFlight** GitHub Actions workflow (macOS). See [`ios/TESTFLIGHT.md`](ios/TESTFLIGHT.md) for Apple Developer / App Store Connect setup, required secrets, and the internal beta checklist.

```bash
# After secrets are configured: Actions → TestFlight → Run workflow
# Or on a Mac with env vars set:
cd ios && ./scripts/beta_testflight.sh
```

### Configurations

| Xcode config | `API_ENVIRONMENT` | `API_BASE_URL` |
| --- | --- | --- |
| Debug | `dev` | `http://127.0.0.1:8000` |
| Staging | `staging` | `https://api.staging.northstar.app` |
| Release | `prod` | `https://api.northstar.app` |

Defined in `ios/Config/*.xcconfig` and mirrored by `config/env.*.example` for the API.

## Locked product decisions

- **Client:** SwiftUI (not React Native)
- **Launch scope:** dual 八字 + 紫微
- **Design:** 水墨 (墨黑 / 硃紅 / gold / parchment)
- **Pricing:** $7.99/mo (see NS-42 / NS-43)

## Next stories

- Engines continue via the Notion Development Stories board (see `stories/`)
- **Daily engagement research automation** — research + draft Notion UX/retention stories: `docs/agent-loop/daily-engagement-research-writer.md` (paste prompt from `.cursor/automations/daily-engagement-research-writer.prompt.md`)

## License

Proprietary — all rights reserved.
