# NorthStar

Traditional Chinese astrology app — **八字 + 紫微** dual core.  
iOS-first (**SwiftUI**) · optional chart API (**FastAPI**).

**Brand:** user-facing name is always **NorthStar** (not BeiChen / BěiChén).  
Optional cultural note only: 北辰. Bundle ID stays `app.beichen.ios` until a dedicated App Store migration.

## What’s on `main` now

| Area | Status |
| --- | --- |
| Offline natal 八字 + daily 流日 | Shipped (NS-72–76) |
| 命盤 life brief (日主 × 月令 × 十神) | Shipped (NS-83–85) |
| 格局 · 喜用神 · allowlisted 神煞 | Shipped (NS-12) — no fear-based 災煞 dump |
| Dual-chart API (八字 + 紫微) | Shipped; optional sync |
| 紫微 engines through 星曜亮度 | Shipped (NS-13–18) |
| Fly.io chart API + TestFlight pipeline | Ready to deploy / upload from a Mac |

Privacy: birth data is for 排盤與生活建議 only — never sold or shared for marketing.

## Repository layout

```text
├── ios/                 # SwiftUI app (XcodeGen → NorthStar.xcodeproj)
├── backend/             # FastAPI (+ Dockerfile for Fly.io / later ECS)
├── infra/               # docker-compose (Postgres 16 / Redis 7) + Terraform staging
├── config/              # Shared env templates (dev / staging / prod / fly)
├── stories/             # Automation backlog / tracker (synced from Notion)
├── docs/agent-loop/     # Cursor Automation prompts (engagement research)
└── .github/workflows/   # CI + TestFlight
```

## Quick start — iOS (Mac)

```bash
cd ios
./scripts/generate_project.sh
open NorthStar.xcodeproj
```

1. Scheme **NorthStar**, iPhone simulator (iOS **17+**).
2. Run (⌘R). Onboarding → **每日** works offline after birth data.
3. **命盤** shows natal brief, 格局／喜用, and sparse 神煞小注. Optional: tap **同步** when the API is reachable.

### TestFlight

See [`ios/TESTFLIGHT.md`](ios/TESTFLIGHT.md). Current beta: **0.5.0** (build 5).

```bash
cd ios
./scripts/push_testflight_0_5_0.sh   # Mac + Xcode + ASC API key
# or: Actions → TestFlight → Run workflow (after secrets are set)
```

### Configurations

| Xcode config | `API_ENVIRONMENT` | `API_BASE_URL` |
| --- | --- | --- |
| Debug | `dev` | `http://127.0.0.1:8000` |
| Staging | `staging` | `https://northstar-api.fly.dev` |
| Release | `prod` | `https://northstar-api.fly.dev` *(swap to `api.northstar.app` when DNS is ready)* |

Defined in `ios/Config/*.xcconfig`. Mirror with `config/env.*.example`.

## Quick start — API (optional)

Daily guidance does **not** require the API. Use it for full dual-chart enrichment.

```bash
# local
cp config/env.dev.example config/env.dev   # optional
./backend/scripts/run_api.sh
curl -s http://127.0.0.1:8000/health
# {"status":"ok","service":"NorthStar","env":"dev",...}

# Fly.io (recommended while traffic is low)
cd backend
# once: fly auth login && fly apps create northstar-api
./scripts/fly_deploy.sh
# docs: backend/FLY.md
```

Default Fly app: `northstar-api` · region `sin` · scale-to-zero. Same monorepo — no separate backend repo.

### Backend tests

```bash
cd backend
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt -r requirements-dev.txt
APP_ENV=dev pytest -q
```

## Local data plane (Postgres 16 + Redis 7)

```bash
docker compose -f infra/docker-compose.yml up -d
```

## Staging AWS (Terraform) — defer until scale

`infra/terraform/staging` provisions VPC, ECS Fargate, RDS 16, Redis 7, S3/CloudFront, Secrets Manager, CloudWatch (+ Datadog/Sentry hooks). Prefer **Fly.io** until traffic justifies AWS.

```bash
cd infra/terraform/staging
terraform init
terraform plan -var="api_image=<ecr-uri>"
```

## Prerequisites

| Area | Tooling |
| --- | --- |
| Backend | Python 3.12+, pip |
| iOS | macOS + Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) |
| Fly (optional) | [`flyctl`](https://fly.io/docs/hands-on/install-flyctl/) |

**Deployment target:** iOS **17+** (SwiftData).

## Locked product decisions

- **Client:** SwiftUI (not React Native)
- **Launch scope:** dual 八字 + 紫微
- **Offline-first:** natal + daily 流日 on-device; API is enrichment
- **神煞 policy:** allowlist + reframe glossary only — no 喪門／血刃 fear dumps
- **Design:** 水墨 (墨黑 / 硃紅 / gold / parchment)
- **Pricing:** $7.99/mo (see NS-42 / NS-43)

## Product docs & automations

- Notion Development Stories + Product Spec (canonical planning)
- Story tracker mirror: `stories/`
- Daily engagement research automation: [`docs/agent-loop/daily-engagement-research-writer.md`](docs/agent-loop/daily-engagement-research-writer.md)  
  Prompt: `.cursor/automations/daily-engagement-research-writer.prompt.md`

## License

Proprietary — all rights reserved.
