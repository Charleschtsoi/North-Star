"""NS-47 — Explore 命理學堂 glossary (Phase 2).

Acceptance criteria:
  AC1: Glossaries: 干支/十神/五行/神煞 + 十四主星/十二宮/四化/輔煞
  AC2: 八字 vs 紫微 comparison guide
  AC3: Linked from chart tap explanations
  AC4: Content editable without app release (CMS or MD in backend)
"""

from __future__ import annotations

from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.services.glossary import (
    CONTENT_DIR,
    ENTRIES_DIR,
    build_catalog,
    content_is_markdown_cms,
    get_entry,
    required_category_ids,
    reset_glossary_cache,
    resolve_term,
)

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"
IOS_TESTS = REPO_ROOT / "ios" / "NorthStarTests"


@pytest.fixture(autouse=True)
def _reset_cache():
    reset_glossary_cache()
    yield
    reset_glossary_cache()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


# --- AC1: Required glossary categories ---


class TestGlossaryCategories:
    def test_required_category_ids_present(self):
        catalog = build_catalog()
        ids = {c.id for c in catalog.categories}
        assert required_category_ids().issubset(ids)

    def test_category_titles_cover_spec_terms(self):
        catalog = build_catalog()
        titles = " ".join(c.title_zh for c in catalog.categories)
        for needle in (
            "天干地支",
            "十神",
            "五行",
            "神煞",
            "十四主星",
            "十二宮",
            "四化",
            "輔煞",
        ):
            assert needle in titles

    def test_each_category_entry_loads(self):
        catalog = build_catalog()
        for cat in catalog.categories:
            entry = get_entry(cat.entry_key)
            assert entry is not None, cat.entry_key
            assert entry.body_md.strip()
            assert entry.title_zh

    def test_api_catalog(self, client: TestClient):
        resp = client.get("/glossary")
        assert resp.status_code == 200
        body = resp.json()
        assert body["editable_without_release"] is True
        assert body["entry_count"] >= 9
        ids = {c["id"] for c in body["categories"]}
        assert required_category_ids().issubset(ids)


# --- AC2: Comparison guide ---


class TestComparisonGuide:
    def test_guide_in_catalog(self):
        catalog = build_catalog()
        assert any(g.id == "bazi_vs_ziwei" for g in catalog.guides)
        guide = next(g for g in catalog.guides if g.id == "bazi_vs_ziwei")
        entry = get_entry(guide.entry_key)
        assert entry is not None
        assert "八字" in entry.body_md
        assert "紫微" in entry.body_md

    def test_api_guide_entry(self, client: TestClient):
        resp = client.get("/glossary/entries/guide.bazi_vs_ziwei")
        assert resp.status_code == 200
        body = resp.json()
        assert body["system"] == "guide"
        assert "並讀" in body["body_md"] or "八字" in body["body_md"]


# --- AC3: Chart-tap resolve + iOS link surfaces ---


class TestChartTapLinks:
    def test_resolve_major_star(self):
        result = resolve_term("紫微", system_hint="ziwei")
        assert result.found
        assert result.entry_key == "ziwei.star.紫微"
        assert get_entry(result.entry_key) is not None

    def test_resolve_palace(self):
        result = resolve_term("命宮", system_hint="ziwei")
        assert result.found
        assert result.entry_key == "ziwei.palace.命宮"

    def test_resolve_shishen(self):
        result = resolve_term("正財", system_hint="bazi")
        assert result.found
        assert result.entry_key == "bazi.shishen"

    def test_resolve_ambiguous_qisha_by_system(self):
        bazi = resolve_term("七殺", system_hint="bazi")
        ziwei = resolve_term("七殺", system_hint="ziwei")
        assert bazi.entry_key == "bazi.shishen"
        assert ziwei.entry_key == "ziwei.star.七殺"

    def test_api_resolve(self, client: TestClient):
        resp = client.get(
            "/glossary/resolve",
            params={"term": "貪狼", "system": "ziwei"},
        )
        assert resp.status_code == 200
        body = resp.json()
        assert body["found"] is True
        assert body["entry_key"] == "ziwei.star.貪狼"

    def test_interpretation_loader_links_glossary(self):
        path = IOS / "Views" / "InterpretationCardLoader.swift"
        source = path.read_text(encoding="utf-8")
        assert "Glossary" in source or "glossary" in source
        # NS-69 handoff CTA replaced legacy 「學多一點」 copy.
        assert (
            "命理學堂" in source
            or "學多一點" in source
            or "ChartExploreCatalog" in source
            or "了解這個概念" in source
        )

    def test_shensha_sheet_links_glossary(self):
        path = IOS / "Views" / "ShenShaSection.swift"
        source = path.read_text(encoding="utf-8")
        assert "glossary" in source.lower() or "Glossary" in source
        # NS-69 handoff CTA replaced legacy 「學多一點」 copy.
        assert (
            "命理學堂" in source
            or "學多一點" in source
            or "ChartExploreCatalog" in source
            or "了解這個概念" in source
        )

    def test_explore_home_hosts_academy(self):
        path = IOS / "Views" / "ExploreHomeView.swift"
        source = path.read_text(encoding="utf-8")
        assert "命理學堂" in source
        assert "GlossaryAcademyView" in source or "glossary" in source.lower()


# --- AC4: Markdown CMS without app release ---


class TestMarkdownCMS:
    def test_content_lives_as_markdown(self):
        assert CONTENT_DIR.is_dir()
        assert ENTRIES_DIR.is_dir()
        md_files = list(ENTRIES_DIR.glob("*.md"))
        assert len(md_files) >= 9
        assert content_is_markdown_cms() is True

    def test_entry_source_is_markdown(self, client: TestClient):
        resp = client.get("/glossary/entries/bazi.ganzhi")
        assert resp.status_code == 200
        assert resp.json()["source"] == "markdown"

    def test_missing_entry_404(self, client: TestClient):
        resp = client.get("/glossary/entries/does.not.exist")
        assert resp.status_code == 404

    def test_ios_glossary_service_hits_api(self):
        service = IOS / "Services" / "GlossaryService.swift"
        client = IOS / "Networking" / "APIClient.swift"
        assert service.is_file()
        assert client.is_file()
        service_src = service.read_text(encoding="utf-8")
        client_src = client.read_text(encoding="utf-8")
        assert "fetchGlossaryCatalog" in service_src
        assert "/glossary" in client_src

    def test_ios_unit_tests_exist(self):
        path = IOS_TESTS / "GlossaryAcademyTests.swift"
        assert path.is_file()
        source = path.read_text(encoding="utf-8")
        assert "NS-47" in source or "命理學堂" in source
