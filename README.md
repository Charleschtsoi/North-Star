# 北辰 BěiChén (North Star)

Traditional Chinese astrology app — **八字 + 紫微** dual core.  
iOS-first with **SwiftUI**, backend **FastAPI**.

> Story **NS-01**: monorepo scaffold (this PR).

## Repository layout

```text
├── ios/                 # SwiftUI app (XcodeGen → BeiChen.xcodeproj)
├── backend/             # FastAPI API (+ Dockerfile for ECS)
├── infra/               # docker-compose (Postgres 16 / Redis 7) + Terraform staging
├── config/              # Shared env templates (dev / staging / prod)
├── stories/             # Automation backlog / tracker (synced from Notion)
└── .github/workflows/   # CI
```

## Local data plane (Postgres 16 + Redis 7)

```bash
docker compose -f infra/docker-compose.yml up -d
```

## Staging AWS (Terraform, ap-southeast-1)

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
# terraform apply  # requires AWS credentials for the BeiChen account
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
# {"status":"ok","service":"BeiChen","env":"dev",...}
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
open BeiChen.xcodeproj
```

1. Select the **BeiChen** scheme, an iPhone simulator (iOS 17+).
2. Ensure the API is running locally.
3. Run (⌘R). The home screen calls `GET /health`.

Simulator → localhost works via `http://127.0.0.1:8000` (Info.plist allows local networking).

### Configurations

| Xcode config | `API_ENVIRONMENT` | `API_BASE_URL` |
| --- | --- | --- |
| Debug | `dev` | `http://127.0.0.1:8000` |
| Staging | `staging` | `https://api.staging.beichen.app` |
| Release | `prod` | `https://api.beichen.app` |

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
