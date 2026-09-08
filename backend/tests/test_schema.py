"""NS-03 acceptance tests — core DB schema (users, charts, readings, friendships)."""

from __future__ import annotations

import ast
import importlib
import re
import sys
from io import StringIO
from pathlib import Path

import pytest
from alembic import command
from alembic.config import Config
from alembic.script import ScriptDirectory
from sqlalchemy import Enum as SAEnum
from sqlalchemy import inspect as sa_inspect
from sqlalchemy.dialects import postgresql

from app.models import (
    Base,
    BirthTimePrecision,
    Chart,
    CompatibilityReport,
    DailyReading,
    Friendship,
    User,
)
from app.models.chart import DUAL_CHART_JSON_EXAMPLE
from app.models.friendship import FriendshipStatus

REPO_ROOT = Path(__file__).resolve().parents[2]
BACKEND = REPO_ROOT / "backend"
ALEMBIC_INI = BACKEND / "alembic.ini"
MIGRATION = BACKEND / "alembic" / "versions" / "20260730_ns03_core_schema.py"

REQUIRED_TABLES = {
    "users",
    "charts",
    "daily_readings",
    "friendships",
    "compatibility_reports",
}

USER_BIRTH_COLUMNS = {
    "birth_date",
    "birth_time",
    "birth_time_precision",
    "birth_city",
    "birth_lat",
    "birth_lng",
    "timezone_at_birth",
}


def _migration_source() -> str:
    return MIGRATION.read_text(encoding="utf-8")


def _alembic_script_dir() -> ScriptDirectory:
    cfg = Config(str(ALEMBIC_INI))
    return ScriptDirectory.from_config(cfg)


# --- AC: Tables exist ---


def test_metadata_defines_all_required_tables() -> None:
    assert REQUIRED_TABLES.issubset(set(Base.metadata.tables))


def test_models_export_all_core_classes() -> None:
    models = importlib.import_module("app.models")
    for name in (
        "User",
        "Chart",
        "DailyReading",
        "Friendship",
        "CompatibilityReport",
        "BirthTimePrecision",
    ):
        assert hasattr(models, name)


def test_migration_creates_all_required_tables() -> None:
    src = _migration_source()
    for table in REQUIRED_TABLES:
        assert f'"{table}"' in src
        assert "create_table" in src


# --- AC: charts.chart_json JSONB supports 八字 + 紫微 ---


def test_chart_json_column_is_postgres_jsonb() -> None:
    col = Chart.__table__.c.chart_json
    assert isinstance(col.type, postgresql.JSONB)


def test_dual_chart_json_example_has_bazi_and_ziwei() -> None:
    assert "bazi" in DUAL_CHART_JSON_EXAMPLE
    assert "ziwei" in DUAL_CHART_JSON_EXAMPLE
    assert "pillars" in DUAL_CHART_JSON_EXAMPLE["bazi"]
    assert "palaces" in DUAL_CHART_JSON_EXAMPLE["ziwei"]
    assert "identity" in DUAL_CHART_JSON_EXAMPLE


def test_migration_declares_chart_json_as_jsonb() -> None:
    src = _migration_source()
    assert "chart_json" in src
    assert "postgresql.JSONB" in src
    chart_src = (BACKEND / "app" / "models" / "chart.py").read_text(encoding="utf-8")
    assert "八字" in chart_src and "紫微" in chart_src


def test_compatibility_and_transit_also_use_jsonb() -> None:
    assert isinstance(DailyReading.__table__.c.transit_data.type, postgresql.JSONB)
    assert isinstance(
        CompatibilityReport.__table__.c.compatibility_json.type,
        postgresql.JSONB,
    )


# --- AC: Birth fields ---


def test_users_have_required_birth_fields() -> None:
    columns = set(User.__table__.c.keys())
    assert USER_BIRTH_COLUMNS.issubset(columns)


def test_birth_time_precision_enum_values() -> None:
    assert {m.value for m in BirthTimePrecision} == {"exact", "shichen", "unknown"}
    col = User.__table__.c.birth_time_precision
    assert isinstance(col.type, SAEnum)
    assert set(col.type.enums) == {"exact", "shichen", "unknown"}


def test_migration_includes_birth_fields_and_precision_enum() -> None:
    src = _migration_source()
    for col in USER_BIRTH_COLUMNS:
        assert col in src
    assert 'name="birth_time_precision"' in src
    assert '"exact"' in src and '"shichen"' in src and '"unknown"' in src


# --- AC: Alembic / migrations ready for staging ---


def test_alembic_ini_and_env_exist() -> None:
    assert ALEMBIC_INI.is_file()
    assert (BACKEND / "alembic" / "env.py").is_file()
    assert (BACKEND / "alembic" / "README.md").is_file()


def test_alembic_heads_to_latest_revision() -> None:
    script = _alembic_script_dir()
    heads = script.get_heads()
    assert heads == ["20260908_ns39"]


def test_alembic_env_rewrites_asyncpg_url_for_sync_driver() -> None:
    env_src = (BACKEND / "alembic" / "env.py").read_text(encoding="utf-8")
    assert "postgresql+psycopg://" in env_src
    assert "asyncpg" in env_src
    assert "staging" in env_src.lower() or "Secrets Manager" in env_src


def test_offline_migration_sql_contains_core_ddl(
    tmp_path: Path,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Generate offline SQL (no live DB) — staging apply uses the same revision."""
    monkeypatch.setenv(
        "DATABASE_URL",
        "postgresql+psycopg://beichen:beichen@localhost:5432/beichen",
    )
    cfg = Config(str(ALEMBIC_INI))
    buf = StringIO()
    old = sys.stdout
    try:
        sys.stdout = buf
        command.upgrade(cfg, "head", sql=True)
    finally:
        sys.stdout = old
    sql = buf.getvalue()
    (tmp_path / "upgrade.sql").write_text(sql, encoding="utf-8")

    for table in REQUIRED_TABLES:
        assert table in sql
    assert "JSONB" in sql or "jsonb" in sql.lower()
    assert "ix_daily_readings_user_id_reading_date" in sql
    assert "ix_charts_user_id" in sql


def test_staging_readme_documents_alembic_upgrade() -> None:
    readme = (BACKEND / "alembic" / "README.md").read_text(encoding="utf-8")
    assert "alembic upgrade head" in readme
    assert "staging" in readme.lower()
    assert "Secrets Manager" in readme or "DATABASE_URL" in readme


# --- AC: Indexes for user_id + reading_date lookups ---


def test_daily_readings_index_on_user_id_and_reading_date() -> None:
    index_cols = {
        tuple(idx.columns.keys()): idx.name for idx in DailyReading.__table__.indexes
    }
    assert ("user_id", "reading_date") in index_cols
    assert index_cols[("user_id", "reading_date")] == "ix_daily_readings_user_id_reading_date"


def test_charts_index_on_user_id() -> None:
    names = {idx.name for idx in Chart.__table__.indexes}
    assert "ix_charts_user_id" in names


def test_migration_creates_lookup_indexes() -> None:
    src = _migration_source()
    assert "ix_daily_readings_user_id_reading_date" in src
    assert '["user_id", "reading_date"]' in src
    assert "ix_charts_user_id" in src
    assert "ix_daily_readings_reading_date" in src


def test_friendship_status_enum() -> None:
    assert {m.value for m in FriendshipStatus} == {"pending", "accepted"}
    assert Friendship.__tablename__ == "friendships"


def test_mapper_configuration_is_valid() -> None:
    """Ensure relationships resolve (no InvalidRequestError)."""
    sa_inspect(User)
    sa_inspect(Chart)
    sa_inspect(DailyReading)
    sa_inspect(Friendship)
    sa_inspect(CompatibilityReport)


def test_migration_module_parses_and_exposes_upgrade_downgrade() -> None:
    src = _migration_source()
    tree = ast.parse(src)
    names = {node.name for node in tree.body if isinstance(node, ast.FunctionDef)}
    assert "upgrade" in names and "downgrade" in names
    assert re.search(r'revision:\s*str\s*=\s*"20260730_ns03"', src)
