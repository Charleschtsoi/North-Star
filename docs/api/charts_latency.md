# `POST /charts/generate` latency targets (NS-20)

Unified dual-chart serialization (八字 + 紫微) is cached in Redis by
normalized birth inputs + 四化 school settings. Targets below are for a
warm API process in `ap-southeast-1` (or equivalent local Docker Compose).

| Path | Definition | Target (p95) | Notes |
| --- | --- | --- | --- |
| **Cached (HIT)** | Redis (or in-process fallback) returns a prior payload | **≤ 50 ms** | No engine cast; JSON deserialize only |
| **Cold (MISS)** | Full `generate_dual_chart` — calendar, 四柱, 十二宮, stars, 四化 | **≤ 500 ms** | First request for a birth+school key |

## Cache key

```
ns:chart:v1:{sha256(canonical_json)}
```

Canonical JSON fields (sorted keys):

- `calendar`, `year`, `month`, `day`, `hour`, `minute`, `gender`
- `latitude` / `longitude` rounded to 4 decimal places
- `timezone_name`, `is_leap`, `zi_policy`
- `sihua_school` (中州派 / 三合派 / custom)

TTL: **7 days** (natal charts are deterministic for a given key).

## Observability

Responses include header `X-Cache: HIT` or `X-Cache: MISS`. OpenAPI schema
for request/response lives at `/openapi.json` (`ChartGenerateRequest` /
`ChartGenerateResponse`).

## Local verification

```bash
# cold then warm — compare wall times
time curl -sS -X POST http://127.0.0.1:8000/charts/generate -H 'Content-Type: application/json' -d @payload.json -D - -o /dev/null
time curl -sS -X POST http://127.0.0.1:8000/charts/generate -H 'Content-Type: application/json' -d @payload.json -D - -o /dev/null
```
