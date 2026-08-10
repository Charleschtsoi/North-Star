# Deploy BeiChen API on Fly.io

**No separate GitHub repo.** Fly builds `backend/Dockerfile` from this monorepo.

Cost posture: scale-to-zero (`min_machines_running = 0`), Singapore (`sin`), no Postgres/Redis until Tier 2 accounts.

## One-time setup (your Mac)

1. Install CLI: https://fly.io/docs/hands-on/install-flyctl/
2. Log in: `fly auth login`
3. From repo:

```bash
cd ~/Developer/North-Star/backend
fly apps create beichen-api   # skip if fly.toml app already exists on your account
fly deploy
```

Optional secrets (only if you use them later):

```bash
fly secrets set SENTRY_DSN=... JWT_SECRET=...
```

Chart generate (`POST /charts/generate`) is **stateless** — no DB required for TestFlight Tier 1.

## Verify

```bash
fly status
curl -sS https://beichen-api.fly.dev/health | jq .
curl -sS -X POST https://beichen-api.fly.dev/charts/generate \
  -H 'Content-Type: application/json' \
  -d '{"calendar":"solar","year":1992,"month":7,"day":18,"hour":14,"minute":5,"gender":"male","latitude":22.3193,"longitude":114.1694,"timezone_name":"Asia/Hong_Kong","is_leap":false,"sihua_school":"zhongzhou"}'
```

## Point the iOS app

Until custom DNS is ready, set Release/Staging base URL to the Fly hostname:

- Temporary: `https://beichen-api.fly.dev`
- Later: CNAME `api.beichen.app` → Fly (see `fly certs add api.beichen.app`)

Update `ios/Config/Release.xcconfig` (`API_BASE_URL`) and ship a new TestFlight build.

Helper:

```bash
./scripts/fly_deploy.sh
```

## Custom domain (`api.beichen.app`)

```bash
fly certs add api.beichen.app
# Add the DNS records Fly prints (A/AAAA or CNAME) at your DNS host
fly certs show api.beichen.app
```

## Cost tips

- Keep `min_machines_running = 0` while user count is low (cold start on first sync is OK).
- Do not add Fly Postgres/Redis until Sign in with Apple / multi-device.
- Daily 八字 stays on-device — API traffic should stay sparse.

## AWS later

Same Dockerfile can move to App Runner / ECS without a repo split. Fly is the cheap Tier 1 host now.
