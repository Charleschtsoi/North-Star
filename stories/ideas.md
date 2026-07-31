# Ideas parking lot

Improvements noticed during implementation that are out of story scope.

- Local `docker compose` profile for full API + Postgres + Redis one-shot (`make up`)
- Terraform remote state (S3 + DynamoDB lock) once AWS account is provisioned
- GitHub Actions OIDC → AWS deploy workflow (apply staging after merge)
- Align `config/env.dev.example` DATABASE_URL with `infra/docker-compose.yml` credentials (beichen_dev_only / db `beichen`)
- ECS one-shot migrate task definition that runs `alembic upgrade head` before new API tasks receive traffic
- Revisit Alex Bazi mock JSON day pillar (丙午) vs engine/sxtwl (乙未 for 1992-07-18) when writing golden 排盤 fixtures for NS-09
