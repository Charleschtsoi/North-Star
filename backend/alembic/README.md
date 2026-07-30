"""Staging migration notes for NS-03.

## Apply locally (docker-compose Postgres 16)

```bash
docker compose -f infra/docker-compose.yml up -d postgres
cd backend
export DATABASE_URL=postgresql+psycopg://beichen:beichen_dev_only@localhost:5432/beichen
alembic upgrade head
```

## Apply in staging (RDS)

1. Ensure ECS task / one-shot migrate job has ``DATABASE_URL`` from Secrets Manager
   (``beichen-staging/app-env``).
2. From the API image (or CI migrate step):

```bash
APP_ENV=staging alembic upgrade head
```

3. Verify: ``alembic current`` shows ``20260730_ns03``.

IaC for RDS itself is NS-02; this revision is the first application schema.
"""
