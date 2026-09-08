"""NS-39 — AI RAG knowledge base for 命理 interpretations.

Acceptance criteria:
  AC1: Curated corpus chunked by (star, palace, aspect) / 十神 themes
  AC2: Embeddings in pgvector or Pinecone (pgvector schema + memory store)
  AC3: Retrieval used in daily + card prompts
  AC4: Domain expert review workflow for new chunks
"""

from __future__ import annotations

import ast
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.ai.cache import reset_interpretation_cache
from app.ai.prompts import (
    prompt_injects_context,
    render_daily_prompt,
    render_palace_prompt,
    render_star_prompt,
)
from app.ai.rag.corpus import chunk_keys, load_approved_chunks, load_curated_corpus, reset_corpus_cache
from app.ai.rag.embeddings import EMBEDDING_DIM, cosine_similarity, embed_text
from app.ai.rag.retrieve import (
    format_rag_context,
    reset_rag_index,
    retrieve_for_daily,
    retrieve_for_palace,
    retrieve_for_star,
)
from app.ai.rag.review import (
    approve_chunk,
    list_pending_reviews,
    reject_chunk,
    submit_chunk_for_review,
)
from app.ai.rag.store import InMemoryVectorStore, PgVectorStore, get_vector_store, reset_vector_store
from app.ai.service import interpret_star
from app.main import create_app
from app.services.daily_batch import ground_daily_reading_text

REPO_ROOT = Path(__file__).resolve().parents[2]
MIGRATION = (
    REPO_ROOT
    / "backend"
    / "alembic"
    / "versions"
    / "20260908_ns39_knowledge_chunks.py"
)


@pytest.fixture(autouse=True)
def _reset_rag_state():
    reset_corpus_cache()
    reset_rag_index()
    reset_interpretation_cache()
    yield
    reset_corpus_cache()
    reset_rag_index()
    reset_interpretation_cache()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


# --- AC1: Curated corpus chunked by (star, palace, aspect) / 十神 ---


class TestCuratedCorpusChunking:
    def test_corpus_has_ziwei_star_palace_aspect_keys(self):
        chunks = load_approved_chunks()
        assert len(chunks) >= 10
        ziwei = [c for c in chunks if c.system == "ziwei"]
        assert ziwei
        for c in ziwei:
            keys = chunk_keys(c)
            assert keys["star"] or keys["palace"]
            assert keys["aspect"]

    def test_corpus_has_bazi_shishen_themes(self):
        bazi = [c for c in load_approved_chunks() if c.system == "bazi"]
        assert bazi
        assert all(c.shishen for c in bazi)
        themes = {c.shishen for c in bazi}
        assert "正官" in themes or "偏財" in themes

    def test_texts_are_traditional_chinese_primary(self):
        sample = next(c for c in load_approved_chunks() if c.system == "ziwei")
        assert sample.text_zh
        # Must contain CJK characters
        assert any("\u4e00" <= ch <= "\u9fff" for ch in sample.text_zh)


# --- AC2: Embeddings in pgvector (schema) or compatible float vectors ---


class TestEmbeddingsPgvector:
    def test_embedding_dim_matches_pgvector_migration(self):
        vec = embed_text("紫微 命宮 廟")
        assert len(vec) == EMBEDDING_DIM == 64
        assert abs(sum(v * v for v in vec) - 1.0) < 1e-5

    def test_similar_queries_rank_higher(self):
        same = embed_text("紫微 命宮 nature")
        assert abs(cosine_similarity(same, same) - 1.0) < 1e-6
        a = embed_text("紫微 命宮 nature")
        b = embed_text("紫微 命宮 北極星 nature")
        c = embed_text("偏財 十神 theme 流動機會")
        assert cosine_similarity(a, b) > cosine_similarity(a, c)

    def test_memory_store_holds_embeddings_like_pgvector(self):
        store = get_vector_store()
        assert store.backend_name in {"memory", "pgvector"}
        assert store.count() >= 10
        hits = store.search("紫微 命宮", top_k=3, system="ziwei")
        assert hits
        assert hits[0].chunk.star == "紫微" or "紫微" in hits[0].chunk.text_zh

    def test_migration_declares_pgvector_extension_and_vector_column(self):
        source = MIGRATION.read_text(encoding="utf-8")
        assert "CREATE EXTENSION IF NOT EXISTS vector" in source
        assert "vector(64)" in source
        assert "knowledge_chunks" in source
        # Ensure module parses
        ast.parse(source)

    def test_pgvector_store_class_exists_for_production(self):
        assert PgVectorStore.backend_name == "pgvector"
        assert hasattr(PgVectorStore, "search")
        assert hasattr(InMemoryVectorStore, "search")


# --- AC3: Retrieval used in daily + card prompts ---


class TestRetrievalInPrompts:
    def test_star_prompt_includes_rag_fragments(self):
        hits = retrieve_for_star(star_name_zh="紫微", palace_name_zh="命宮")
        assert hits
        rag = format_rag_context(hits, locale="zh-TW")
        prompt = render_star_prompt(
            star_name_zh="紫微",
            palace_name_zh="命宮",
            palace_branch_zh="午",
            brightness_zh="廟",
            sihua_kind_zh=None,
            locale="zh-TW",
            rag_context=rag,
        )
        assert "RAG knowledge fragments" in prompt
        assert prompt_injects_context(prompt, star="紫微", palace="命宮")
        # At least one curated fragment body appears
        assert any(h.chunk.text_zh in prompt for h in hits)

    def test_palace_prompt_includes_rag_fragments(self):
        hits = retrieve_for_palace(palace_name_zh="官祿", stars_summary="天機")
        rag = format_rag_context(hits, locale="zh-TW")
        prompt = render_palace_prompt(
            palace_name_zh="官祿",
            palace_branch_zh="申",
            stars_summary="天機",
            brightness_zh=None,
            sihua_kind_zh=None,
            rag_context=rag,
        )
        assert "RAG knowledge fragments" in prompt
        assert "官祿" in prompt

    def test_daily_prompt_includes_rag_fragments(self):
        hits = retrieve_for_daily(
            ziwei_star="太陽",
            ziwei_palace="遷移",
            shishen="正官",
        )
        assert hits
        rag = format_rag_context(hits, locale="zh-TW")
        prompt = render_daily_prompt(
            one_liner="今日流日提醒你放慢一點。",
            ziwei_star="太陽",
            ziwei_palace="遷移",
            shishen="正官",
            rag_context=rag,
        )
        assert "RAG knowledge fragments" in prompt
        assert "今日流日" in prompt
        assert any(h.chunk.text_zh in prompt for h in hits)

    def test_interpret_star_service_wires_rag(self):
        result = interpret_star(
            star_name_zh="紫微",
            palace_name_zh="命宮",
            palace_branch_zh="午",
            brightness_zh="廟",
        )
        assert result.rag_chunk_ids
        assert "RAG knowledge fragments" in result.prompt
        assert result.text_zh

    def test_daily_batch_grounds_reading_with_rag(self):
        transit = {
            "ziwei": {"focus_star": "太陽", "focus_palace": "遷移"},
            "bazi": {"shishen": "正官"},
            "one_liner": "今日流日，順著這股氣走。",
        }
        text, prompt = ground_daily_reading_text(
            "今日流日，順著這股氣走。",
            transit,
        )
        assert "流日" in text
        assert "RAG knowledge fragments" in prompt
        # Grounded text should be longer than the seed (fragment appended)
        assert len(text) >= len("今日流日，順著這股氣走。")


# --- AC4: Domain expert review workflow ---


class TestExpertReviewWorkflow:
    def test_submit_pending_not_retrieved_until_approved(self):
        pending = submit_chunk_for_review(
            system="ziwei",
            star="天梁",
            palace="疾厄",
            aspect="health",
            text_zh="天梁在疾厄，提醒你照顧節奏，而不是預測疾病。",
            text_en="天梁 in 疾厄 is about pacing care, not predicting illness.",
            chunk_id="test-tianliang-jie-pending",
        )
        assert pending.review_status == "pending"
        assert pending.id in {c.id for c in list_pending_reviews()}

        # Pending must not appear in approved-only search.
        store = get_vector_store()
        hits = store.search("天梁 疾厄 health", top_k=10, only_approved=True)
        assert all(h.chunk.id != pending.id for h in hits)

        approved = approve_chunk(pending.id, reviewer_note="domain OK")
        assert approved.review_status == "approved"
        hits2 = store.search("天梁 疾厄 health", top_k=10, only_approved=True)
        assert any(h.chunk.id == pending.id for h in hits2)

    def test_reject_keeps_chunk_out_of_retrieval(self):
        chunk = submit_chunk_for_review(
            system="bazi",
            shishen="食神",
            aspect="theme",
            text_zh="食神草稿——待審。",
            chunk_id="test-shishen-pending-reject",
        )
        rejected = reject_chunk(chunk.id, reviewer_note="tone too vague")
        assert rejected.review_status == "rejected"
        hits = get_vector_store().search("食神", top_k=20, only_approved=True)
        assert all(h.chunk.id != chunk.id for h in hits)

    def test_api_review_and_retrieve_endpoints(self, client: TestClient):
        # Submit
        resp = client.post(
            "/ai/rag/chunks",
            json={
                "system": "ziwei",
                "star": "文昌",
                "palace": "福德",
                "aspect": "wellbeing",
                "text_zh": "文昌入福德，適合把想法寫下來再決定。",
                "chunk_id": "api-wenchang-fude",
            },
        )
        assert resp.status_code == 201, resp.text
        assert resp.json()["review_status"] == "pending"

        pending = client.get("/ai/rag/reviews/pending")
        assert pending.status_code == 200
        assert any(c["id"] == "api-wenchang-fude" for c in pending.json())

        # Approve
        ok = client.post(
            "/ai/rag/chunks/api-wenchang-fude/approve",
            json={"reviewer_note": "approved for MVP corpus"},
        )
        assert ok.status_code == 200
        assert ok.json()["review_status"] == "approved"

        # Retrieve for card
        retrieved = client.post(
            "/ai/rag/retrieve",
            json={
                "query_kind": "star",
                "star_name_zh": "紫微",
                "palace_name_zh": "命宮",
                "top_k": 3,
            },
        )
        assert retrieved.status_code == 200, retrieved.text
        body = retrieved.json()
        assert body["backend"] in {"memory", "pgvector"}
        assert body["chunks"]
        assert "RAG" in body["rag_context"] or body["rag_context"]

        daily = client.post(
            "/ai/rag/retrieve",
            json={
                "query_kind": "daily",
                "star_name_zh": "太陽",
                "palace_name_zh": "遷移",
                "shishen": "正官",
            },
        )
        assert daily.status_code == 200
        assert daily.json()["chunks"]

    def test_bazi_submit_requires_shishen(self, client: TestClient):
        bad = client.post(
            "/ai/rag/chunks",
            json={"system": "bazi", "text_zh": "缺少十神"},
        )
        assert bad.status_code == 422
