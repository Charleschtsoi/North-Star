# Deploy NorthStar API on Fly.io (NS-79)

**No separate GitHub repo.** Fly builds `backend/Dockerfile` from this monorepo.

Cost posture: scale-to-zero (`min_machines_running = 0`), Singapore (`sin`), no Postgres/Redis until Tier 2 accounts.

iOS bundle ID remains `app.beichen.ios` (App Store Connect cannot change it). API host uses **northstar** naming.

## Tier 1 contract

| Concern | Tier 1 (this story) |
| --- | --- |
| Host | `northstar-api` in region `sin` |
| Endpoints | `GET /health`, `POST /charts/generate` |
| Postgres | **None** (`AUTH_PERSIST_DB=false`) |
| Redis | **None** (empty `REDIS_URL` → in-process chart cache) |
| Scale | `min_machines_running = 0` (cold start OK) |
| iOS URL | `https://northstar-api.fly.dev` (Staging + Release xcconfig) |

## One-time setup (your Mac — required for live `*.fly.dev`)

Cloud agents cannot `fly auth login`. Run once on a machine with your Fly account:

1. Install CLI: https://fly.io/docs/hands-on/install-flyctl/
2. Log in: `fly auth login`
3. From repo:

```bash
cd ~/Developer/North-Star/backend
fly apps create northstar-api   # skip if fly.toml app already exists on your account
./scripts/fly_deploy.sh         # wraps: fly deploy --app northstar-api --remote-only
# or: fly deploy
```

If you previously created `beichen-api`, either:
- deploy the new `northstar-api` and point DNS/iOS at it, then `fly apps destroy beichen-api`, or
- `fly apps create northstar-api` fresh (recommended clean name).

Optional secrets (only if you use them later — **not** required for Tier 1 chart sync):

```bash
fly secrets set SENTRY_DSN=... JWT_SECRET=...
```

Chart generate (`POST /charts/generate`) is **stateless** — no DB required for TestFlight Tier 1.

## Verify

```bash
fly status
curl -sS https://northstar-api.fly.dev/health | jq .
curl -sS -X POST https://northstar-api.fly.dev/charts/generate \
  -H 'Content-Type: application/json' \
  -d '{"calendar":"solar","year":1992,"month":7,"day":18,"hour":14,"minute":5,"gender":"male","latitude":22.3193,"longitude":114.1694,"timezone_name":"Asia/Hong_Kong","is_leap":false,"sihua_school":"zhongzhou"}'
```

## Point the iOS app

Until custom DNS is ready, set Release/Staging base URL to the Fly hostname:

- Temporary: `https://northstar-api.fly.dev`
- Later: CNAME `api.northstar.app` → Fly (see `fly certs add api.northstar.app`)

Update `ios/Config/Release.xcconfig` (`API_BASE_URL`) and ship a new TestFlight build.

Helper:

```bash
./scripts/fly_deploy.sh
```

## Custom domain (`api.northstar.app`)

Requires owning `northstar.app` (or similar):

```bash
fly certs add api.northstar.app
# Add the DNS records Fly prints (A/AAAA or CNAME) at your DNS host
fly certs show api.northstar.app
```

## Cost tips

- Keep `min_machines_running = 0` while user count is low (cold start on first sync is OK).
- Do not add Fly Postgres/Redis until Sign in with Apple / multi-device.
- Daily 八字 stays on-device — API traffic should stay sparse.

## AWS later

Same Dockerfile can move to App Runner / ECS without a repo split. Fly is the cheap Tier 1 host now.
