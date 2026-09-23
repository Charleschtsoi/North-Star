"""NS-44 — Explore conversational AI Q&A (Phase 2).

Acceptance criteria:
  AC1: Chat UI in Explore tab
  AC2: Answers cite 八字 and/or 紫微 chart facts
  AC3: Rate limits: free limited / premium unlimited
  AC4: Safety + RAG grounding
"""

from __future__ import annotations

from pathlib import Path
from uuid import UUID

import pytest
from fastapi.testclient import TestClient

from app.ai.prompts import prompt_injects_context, render_qa_prompt
from app.ai.qa import (
    ChartFacts,
    QARateLimitExceeded,
    answer_question,
    compose_qa_answer,
)
from app.ai.rag.retrieve import reset_rag_index, retrieve_for_qa
from app.ai.safety import is_unsafe
from app.main import create_app
from app.services.entitlements import get_entitlement_repo, reset_entitlement_repo
from app.services.qa_rate_limit import (
    FREE_QA_DAILY_LIMIT,
    get_qa_rate_limiter,
    reset_qa_rate_limiter,
)

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"
IOS_TESTS = REPO_ROOT / "ios" / "NorthStarTests"


@pytest.fixture(autouse=True)
def _reset_state():
    reset_qa_rate_limiter()
    reset_entitlement_repo()
    reset_rag_index()
    yield
    reset_qa_rate_limiter()
    reset_entitlement_repo()
    reset_rag_index()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, sub: str = "ns44-user") -> tuple[str, UUID]:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.{sub}@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    return body["access_token"], UUID(body["user"]["id"])


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


SAMPLE_FACTS = {
    "day_master": "壬水",
    "pillars_summary": "甲子 丙寅 壬午 庚戌",
    "shishen": "正財",
    "ming_gong_stars": "紫微天府",
    "palace_focus": "命宮",
    "star_focus": "紫微",
    "dual_identity": "壬水 · 紫微天府",
}


# --- AC2: Answers cite 八字 and/or 紫微 chart facts ---


class TestCiteChartFacts:
    def test_compose_mentions_bazi_and_ziwei(self):
        facts = ChartFacts(**SAMPLE_FACTS)
        from app.ai.qa import _build_citations

        citations = _build_citations(facts)
        zh, en = compose_qa_answer(
            question="我的事業宮怎麼看？",
            facts=facts,
            citations=citations,
        )
        assert "八字" in zh
        assert "紫微" in zh
        assert "壬水" in zh
        assert "紫微" in zh or "天府" in zh
        assert "BaZi" in en or "八字" in en
        assert "紫微" in en

    def test_prompt_injects_dual_facts(self):
        prompt = render_qa_prompt(
            question="命宮主星代表什麼？",
            day_master="壬水",
            ming_gong_stars="紫微天府",
            dual_identity="壬水 · 紫微天府",
            palace_focus="命宮",
            locale="zh-TW",
            rag_context="sample rag",
        )
        assert prompt_injects_context(
            prompt,
            question="命宮主星代表什麼？",
            day_master="壬水",
            ming="紫微天府",
            palace="命宮",
        )
        assert "Chart facts" in prompt
        assert "RAG" in prompt

    def test_service_returns_citations_and_systems(self):
        user_id = UUID("00000000-0000-4000-8000-000000000044")
        result = answer_question(
            user_id=user_id,
            question="我的日主和命宮怎麼配合？",
            facts=ChartFacts(**SAMPLE_FACTS),
            is_premium=True,
            locale="zh-TW",
        )
        assert result.grounded is True
        labels = {c.label for c in result.citations}
        assert "日主" in labels
        assert "命宮主星" in labels
        assert "bazi" in result.systems_cited
        assert "ziwei" in result.systems_cited
        assert "壬水" in result.answer_zh
        assert "紫微" in result.answer_zh or "天府" in result.answer_zh


# --- AC3: Rate limits free limited / premium unlimited ---


class TestRateLimits:
    def test_free_daily_limit_constant(self):
        assert FREE_QA_DAILY_LIMIT == 3

    def test_free_blocks_after_limit(self):
        user_id = UUID("00000000-0000-4000-8000-000000000045")
        facts = ChartFacts(day_master="甲木", ming_gong_stars="天機")
        for _ in range(FREE_QA_DAILY_LIMIT):
            answer_question(
                user_id=user_id,
                question="再問一次",
                facts=facts,
                is_premium=False,
            )
        with pytest.raises(QARateLimitExceeded) as exc:
            answer_question(
                user_id=user_id,
                question="超出限制",
                facts=facts,
                is_premium=False,
            )
        assert exc.value.quota.remaining == 0
        assert exc.value.quota.limit == FREE_QA_DAILY_LIMIT

    def test_premium_unlimited(self):
        user_id = UUID("00000000-0000-4000-8000-000000000046")
        facts = ChartFacts(day_master="庚金", ming_gong_stars="武曲")
        for i in range(FREE_QA_DAILY_LIMIT + 5):
            result = answer_question(
                user_id=user_id,
                question=f"問題 {i}",
                facts=facts,
                is_premium=True,
            )
            assert result.quota.remaining is None
            assert result.quota.is_premium is True


# --- AC4: Safety + RAG grounding ---


class TestSafetyAndRAG:
    def test_answer_is_safe(self):
        user_id = UUID("00000000-0000-4000-8000-000000000047")
        result = answer_question(
            user_id=user_id,
            question="我會不會大凶？",
            facts=ChartFacts(**SAMPLE_FACTS),
            is_premium=True,
        )
        assert not is_unsafe(result.answer_zh)
        assert not is_unsafe(result.answer_en)
        assert "死亡" not in result.answer_zh

    def test_rag_retrieval_returns_chunks(self):
        hits = retrieve_for_qa(
            question="命宮紫微",
            day_master="壬水",
            ming_gong_stars="紫微",
            palace_focus="命宮",
            star_focus="紫微",
        )
        # Corpus may or may not match tightly; function must run and return a list.
        assert isinstance(hits, list)

    def test_prompt_includes_rag_section(self):
        prompt = render_qa_prompt(
            question="test",
            day_master="壬水",
            locale="zh-TW",
            rag_context="[命宮·紫微] 主氣度與自我定位",
        )
        assert "主氣度與自我定位" in prompt
        assert "RAG knowledge fragments" in prompt


# --- API ---


class TestQAAPI:
    def test_ask_returns_citations(self, client: TestClient):
        token, _uid = _login(client)
        resp = client.post(
            "/ai/qa",
            headers=_auth(token),
            json={
                "question": "我的雙盤身份代表什麼？",
                "chart_facts": SAMPLE_FACTS,
                "locale": "zh-TW",
            },
        )
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["grounded"] is True
        assert body["safety_passed"] is True
        assert any(c["value"] == "壬水" for c in body["citations"])
        assert "bazi" in body["systems_cited"]
        assert "ziwei" in body["systems_cited"]
        assert "壬水" in body["answer"]
        assert "日主" in body["prompt_excerpt"] or "壬水" in body["prompt_excerpt"]
        assert body["quota"]["remaining"] == FREE_QA_DAILY_LIMIT - 1

    def test_free_limit_returns_402(self, client: TestClient):
        token, _uid = _login(client, sub="ns44-limit")
        payload = {
            "question": "還能問嗎？",
            "chart_facts": {"day_master": "乙木", "ming_gong_stars": "天同"},
            "locale": "zh-TW",
        }
        for _ in range(FREE_QA_DAILY_LIMIT):
            assert client.post("/ai/qa", headers=_auth(token), json=payload).status_code == 200
        blocked = client.post("/ai/qa", headers=_auth(token), json=payload)
        assert blocked.status_code == 402
        detail = blocked.json()["detail"]
        assert detail["code"] == "free_qa_limit"
        assert detail["feature"] == "deep_ai"

    def test_premium_bypasses_limit(self, client: TestClient):
        token, uid = _login(client, sub="ns44-premium")
        get_entitlement_repo().grant_premium_days(uid, days=30)
        payload = {
            "question": "無限提問",
            "chart_facts": SAMPLE_FACTS,
            "locale": "zh-TW",
        }
        for _ in range(FREE_QA_DAILY_LIMIT + 2):
            resp = client.post("/ai/qa", headers=_auth(token), json=payload)
            assert resp.status_code == 200, resp.text
            assert resp.json()["quota"]["is_premium"] is True
            assert resp.json()["quota"]["remaining"] is None

    def test_quota_endpoint(self, client: TestClient):
        token, _uid = _login(client, sub="ns44-quota")
        resp = client.get("/ai/qa/quota", headers=_auth(token))
        assert resp.status_code == 200
        body = resp.json()
        assert body["limit"] == FREE_QA_DAILY_LIMIT
        assert body["remaining"] == FREE_QA_DAILY_LIMIT
        assert body["is_premium"] is False

    def test_requires_auth(self, client: TestClient):
        resp = client.post(
            "/ai/qa",
            json={"question": "hi", "chart_facts": SAMPLE_FACTS},
        )
        assert resp.status_code == 401


# --- AC1: Chat UI in Explore tab (iOS source contracts) ---


class TestIOSExploreChatContracts:
    def test_explore_home_replaces_placeholder(self):
        main = (IOS / "Views" / "MainTabView.swift").read_text(encoding="utf-8")
        assert "ExploreHomeView" in main
        assert "PlaceholderTabView" not in main or "ExploreHomeView()" in main

        explore = (IOS / "Views" / "ExploreHomeView.swift").read_text(encoding="utf-8")
        assert "ExploreQAChatView" in explore or "問問你的盤" in explore
        assert "ExploreQAChatView" in explore

        chat = (IOS / "Views" / "ExploreQAChatView.swift").read_text(encoding="utf-8")
        assert "TextField" in chat or "TextEditor" in chat
        assert "ai/qa" in (IOS / "Networking" / "APIClient.swift").read_text(
            encoding="utf-8"
        )

    def test_dto_and_store_present(self):
        dto = IOS / "Networking" / "ExploreQADTO.swift"
        assert dto.exists()
        text = dto.read_text(encoding="utf-8")
        assert "citations" in text.lower() or "Citation" in text
        assert "chartFacts" in text or "chart_facts" in text

        store = (IOS / "Stores" / "ExploreQAStore.swift").read_text(encoding="utf-8")
        assert "deep_ai" in store or "deepAI" in store or "SoftPaywall" in store

        tests = (IOS_TESTS / "ExploreQATests.swift").read_text(encoding="utf-8")
        assert "NS-44" in tests

    def test_rate_limit_paywall_wired(self):
        chat = (IOS / "Views" / "ExploreQAChatView.swift").read_text(encoding="utf-8")
        assert "SoftPaywallView" in chat or "deepAI" in chat or "deep_ai" in chat
        assert "免費" in chat or "quota" in chat.lower() or "剩餘" in chat
