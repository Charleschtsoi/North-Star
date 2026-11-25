"""NS-120 acceptance smoke — finite Explore 「問問你的盤」 chart Q&A.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from app.ai.chart_qa import (
    CLOSE_ZH,
    FREE_CHART_QA_DAILY_LIMIT,
    INSUFFICIENT_ZH,
    MAX_TURNS_PER_ENTRY,
    MAX_WORDS,
    PLACEHOLDER_ZH,
    PREMIUM_CHART_QA_DAILY_LIMIT,
    ChartQAFacts,
    ChartQARateLimitExceeded,
    ChartQATurnExceeded,
    answer_chart_question,
    classify_topic,
    compose_chart_qa_answer,
    offline_fallback_answer,
    word_count,
)
from app.main import create_app
from app.services.chart_qa_rate_limit import reset_chart_qa_rate_limiter
from app.services.entitlements import (
    get_entitlement_repo,
    reset_entitlement_repo,
)

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
IOS_TESTS = ROOT / "ios" / "NorthStarTests"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


@pytest.fixture(autouse=True)
def _reset():
    reset_chart_qa_rate_limiter()
    reset_entitlement_repo()
    yield
    reset_chart_qa_rate_limiter()
    reset_entitlement_repo()


@pytest.fixture()
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, suffix: str) -> tuple[str, str]:
    resp = client.post(
        "/auth/apple",
        json={
            "identity_token": f"mock.{suffix}.{suffix}@privaterelay.appleid.com",
            "full_name": suffix,
        },
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    return body["access_token"], body["user"]["id"]


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _facts_payload(**kwargs) -> dict:
    base = {
        "day_master": "壬水",
        "ming_gong_stars": "紫微天府",
        "palace_focus": "命宮",
        "dual_identity": "壬水 · 紫微天府",
    }
    base.update(kwargs)
    return base


# ---------------------------------------------------------------------------
# Unit: composition / caps / safety
# ---------------------------------------------------------------------------


def test_constants_match_acceptance():
    assert MAX_TURNS_PER_ENTRY == 3
    assert MAX_WORDS == 120
    assert FREE_CHART_QA_DAILY_LIMIT == 1
    assert PREMIUM_CHART_QA_DAILY_LIMIT == 5
    assert PLACEHOLDER_ZH == "這對我來說代表什麼？"
    assert CLOSE_ZH == "先消化一下，明天再來"
    assert INSUFFICIENT_ZH.startswith("目前資料不足")


def test_compose_cites_palace_and_day_master():
    facts = ChartQAFacts(
        day_master="壬水",
        ming_gong_stars="紫微天府",
        palace_focus="命宮",
        dual_identity="壬水 · 紫微天府",
    )
    from app.ai.chart_qa import _build_citations

    citations = _build_citations(facts)
    zh, en = compose_chart_qa_answer(
        question="這對我來說代表什麼？",
        facts=facts,
        citations=citations,
    )
    assert "壬水" in zh
    assert "命宮" in zh or "紫微" in zh
    assert "保證" not in zh or "不是保證" in zh
    assert word_count(zh) <= MAX_WORDS
    assert "Day Master" in en or "chart" in en.lower() or "壬水" in en


def test_insufficient_data_message():
    facts = ChartQAFacts()
    zh, en = compose_chart_qa_answer(
        question="hello",
        facts=facts,
        citations=[],
    )
    assert zh == INSUFFICIENT_ZH
    assert "lesson" in en.lower() or "Explore" in en


def test_offline_fallback_marks_offline_and_topics():
    result = offline_fallback_answer(
        question="事業怎麼走比較穩？",
        facts=ChartQAFacts(day_master="庚金", dual_identity="庚金 · 天府"),
        entry_id="explore.career",
        turn_index=1,
        context_key="career",
    )
    assert result.offline is True
    assert result.grounded is True
    assert result.topic == "career"
    assert result.citations
    assert result.word_count <= MAX_WORDS


def test_turn_cap_and_close_message():
    facts = ChartQAFacts(day_master="甲木", dual_identity="甲木 · 紫微")
    third = answer_chart_question(
        user_id=None,
        question="第三次",
        facts=facts,
        is_premium=False,
        entry_id="e1",
        turn_index=3,
        consume_quota=False,
    )
    assert third.session_done is True
    assert third.turns_remaining == 0
    assert third.close_message_zh == CLOSE_ZH

    with pytest.raises(ChartQATurnExceeded):
        answer_chart_question(
            user_id=None,
            question="第四次",
            facts=facts,
            is_premium=False,
            entry_id="e1",
            turn_index=4,
            consume_quota=False,
        )


def test_free_daily_quota_one():
    uid = uuid4()
    facts = ChartQAFacts(day_master="壬水", dual_identity="壬水 · 天機")
    answer_chart_question(
        user_id=uid,
        question="一",
        facts=facts,
        is_premium=False,
        entry_id="e1",
        turn_index=1,
    )
    with pytest.raises(ChartQARateLimitExceeded):
        answer_chart_question(
            user_id=uid,
            question="二",
            facts=facts,
            is_premium=False,
            entry_id="e1",
            turn_index=2,
        )


def test_premium_daily_quota_five():
    uid = uuid4()
    facts = ChartQAFacts(day_master="壬水", dual_identity="壬水 · 天機")
    for i in range(PREMIUM_CHART_QA_DAILY_LIMIT):
        answer_chart_question(
            user_id=uid,
            question=f"q{i}",
            facts=facts,
            is_premium=True,
            entry_id=f"e{i}",
            turn_index=1,
        )
    with pytest.raises(ChartQARateLimitExceeded):
        answer_chart_question(
            user_id=uid,
            question="overflow",
            facts=facts,
            is_premium=True,
            entry_id="eX",
            turn_index=1,
        )


def test_classify_topic_buckets():
    assert classify_topic("感情怎麼走") == "relationship"
    assert classify_topic("hello") == "general"


# ---------------------------------------------------------------------------
# API
# ---------------------------------------------------------------------------


def test_api_chart_qa_happy_path(client: TestClient):
    token, _ = _login(client, "qa120a")
    resp = client.post(
        "/ai/chart-qa",
        headers=_auth(token),
        json={
            "question": "這對我來說代表什麼？",
            "chart_facts": _facts_payload(),
            "locale": "zh-TW",
            "entry_id": "explore.palace",
            "entry_kind": "explore_lesson",
            "turn_index": 1,
            "context_key": "palace",
        },
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    assert body["grounded"] is True
    assert body["citations"]
    assert body["word_count"] <= MAX_WORDS
    assert body["turns_remaining"] == 2
    assert body["session_done"] is False
    assert body["quota"]["limit"] == FREE_CHART_QA_DAILY_LIMIT
    assert "壬水" in body["answer_zh"]


def test_api_turn_three_closes(client: TestClient):
    from uuid import UUID

    token, user_id = _login(client, "qa120b")
    # Grant premium so daily cap does not block 3 turns in one entry.
    get_entitlement_repo().grant_premium_days(UUID(user_id), days=30)

    last = None
    for turn in (1, 2, 3):
        last = client.post(
            "/ai/chart-qa",
            headers=_auth(token),
            json={
                "question": f"追問 {turn}",
                "chart_facts": _facts_payload(),
                "entry_id": "explore.same",
                "entry_kind": "explore_lesson",
                "turn_index": turn,
            },
        )
        assert last.status_code == 200, last.text
    body = last.json()
    assert body["session_done"] is True
    assert body["close_message_zh"] == CLOSE_ZH


def test_api_offline_flag(client: TestClient):
    token, _ = _login(client, "qa120c")
    resp = client.post(
        "/ai/chart-qa",
        headers=_auth(token),
        json={
            "question": "離線也要有教育回答",
            "chart_facts": _facts_payload(),
            "entry_id": "explore.offline",
            "entry_kind": "chart_tap",
            "turn_index": 1,
            "prefer_offline": True,
        },
    )
    assert resp.status_code == 200, resp.text
    assert resp.json()["offline"] is True


def test_api_free_quota_402(client: TestClient):
    token, _ = _login(client, "qa120d")
    first = client.post(
        "/ai/chart-qa",
        headers=_auth(token),
        json={
            "question": "第一次",
            "chart_facts": _facts_payload(),
            "entry_id": "e1",
            "entry_kind": "term_chip",
            "turn_index": 1,
        },
    )
    assert first.status_code == 200, first.text
    second = client.post(
        "/ai/chart-qa",
        headers=_auth(token),
        json={
            "question": "第二次",
            "chart_facts": _facts_payload(),
            "entry_id": "e1",
            "entry_kind": "term_chip",
            "turn_index": 2,
        },
    )
    assert second.status_code == 402
    assert second.json()["detail"]["code"] == "chart_qa_daily_limit"


def test_api_quota_endpoint(client: TestClient):
    token, _ = _login(client, "qa120e")
    resp = client.get("/ai/chart-qa/quota", headers=_auth(token))
    assert resp.status_code == 200
    body = resp.json()
    assert body["limit"] == FREE_CHART_QA_DAILY_LIMIT
    assert body["remaining"] == FREE_CHART_QA_DAILY_LIMIT


# ---------------------------------------------------------------------------
# iOS source contracts
# ---------------------------------------------------------------------------


def test_ios_wires_panel_and_copy():
    session = _read("ios/NorthStar/Models/ChartQASession.swift")
    panel = _read("ios/NorthStar/Views/ChartQAPanelView.swift")
    lesson = _read("ios/NorthStar/Views/ExploreLessonView.swift")
    interpret = _read("ios/NorthStar/Views/InterpretationCardLoader.swift")
    term = _read("ios/NorthStar/Views/DailyTermExplainSheet.swift")
    api = _read("ios/NorthStar/Networking/APIClient.swift")
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    tests = _read("ios/NorthStarTests/ChartQASessionTests.swift")

    assert "這對我來說代表什麼？" in session
    assert "先消化一下，明天再來" in session
    assert "maxTurnsPerEntry = 3" in session
    assert "freeDailyLimit = 1" in session
    assert "premiumDailyLimit = 5" in session
    assert "ChartQAPanelView" in lesson
    assert "ChartQAPanelView" in interpret
    assert "ChartQAPanelView" in term
    assert "ai/chart-qa" in api
    assert "chart_qa_shown" in events
    assert "trackChartQAAsk" in service
    # chart_qa_* must stay outside coreFunnel list.
    core = events.split("static let coreFunnel")[1].split("]")[0]
    assert "chartQAShown" not in core
    assert "chartQAAsk" not in core
    assert "NS-120" in tests
    assert "ChartQASession.placeholderZh" in panel
    assert PLACEHOLDER_ZH in session
    assert CLOSE_ZH in panel or "ChartQASession.closeZh" in panel


def test_backend_router_registers_chart_qa():
    router = _read("backend/app/api/router.py")
    assert "chart_qa" in router
    assert (ROOT / "backend/app/ai/chart_qa.py").is_file()
    assert (ROOT / "backend/app/api/chart_qa.py").is_file()
    assert IOS_TESTS.joinpath("ChartQASessionTests.swift").is_file()
