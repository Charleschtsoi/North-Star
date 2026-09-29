# Phase 3 Outline — 易經占卜 (I Ching)

**Story:** NS-52 · Product Spec §2.4 Secondary Modules · §3.3 Explore · §7 Phase 3  
**Status:** Placeholder only — **not** in MVP / Phase 1 critical path  
**Module home:** Explore tab → 「易經」 stub entry (`YiJingStubView`)

This document locks the Phase 3 product outline so implementation can ship later without re-scoping MVP.

---

## 1. Why it is deferred

| Constraint | Decision |
| --- | --- |
| MVP critical path | Dual 八字 + 紫微 natal, Daily, 合盤 (1 friend), Profile — **no** 易經 required |
| Store / wellness framing (NS-51) | Listing avoids 算命/占卜; Phase 3 module stays behind Explore stub until launch |
| Engine complexity | Hexagram draw + changing-line interpretation is a new engine, not a thin UI on chart JSON |
| Engagement risk | Active “draw now” loops can feel casino-like; Phase 3 must keep agency + finite sessions |

Ship rule: **no live coin toss, no hexagram result, no interpretation API** until a dedicated Phase 3 story replaces this stub.

---

## 2. Hexagram draw outline (起卦)

### 2.1 Inputs

1. Optional question text (user-authored; never required for a “lucky number” gimmick).
2. Draw method picker (default documented for v1):
   - **三枚銅錢法** (three-coin) — primary; six lines bottom→top
   - **蓍草法** (yarrow) — advanced / educational path later
3. Local timestamp + optional seed for audit (not shown as “destiny score”).

### 2.2 Line encoding

Each line is one of four classical outcomes:

| Coins (示例) | Line | Changing? | Symbol |
| --- | --- | --- | --- |
| 三背 | 老陽 | yes → 陰 | ━━ ○ |
| 三字 | 老陰 | yes → 陽 | ╍╍ × |
| 兩背一字 | 少陽 | no | ━━ |
| 兩字一背 | 少陰 | no | ╍╍ |

Six lines assemble:

- **本卦** (primary hexagram) — as drawn
- **之卦** (transformed hexagram) — only if ≥1 changing line (老陽/老陰)

King Wen sequence IDs 1…64 for both 本卦 and 之卦.

### 2.3 Non-goals for draw v1

- No paid “re-draw until you like it”
- No social feed of other users’ hexagrams
- No automatic daily hexagram push (Daily remains 八字×紫微)

---

## 3. Interpretation outline (解卦)

Pipeline (deterministic facts → optional AI prose):

```text
Draw result
  → lookup 本卦 / 之卦 (name_zh, name_en, upper/lower 八卦)
  → identify 動爻 (changing lines) + 用爻 rules (school TBD)
  → structured JSON facts
  → (optional) LLM plain-language card in 北辰 tone (§4.2)
```

### 3.1 Structured facts (typed JSON sketch)

```json
{
  "module": "yijing",
  "phase": 3,
  "method": "three_coin",
  "primary": { "id": 1, "name_zh": "乾", "upper": "乾", "lower": "乾" },
  "transformed": null,
  "changing_lines": [],
  "question_present": false
}
```

### 3.2 Interpretation layers

1. **Trigram pair** — upper/lower 八卦 elemental + image keywords (靜態表).
2. **Hexagram text** — curated 卦辭 / 象辭 excerpts (CMS markdown; Traditional Chinese).
3. **Changing lines** — 爻辭 only for 動爻; if none, stay on 本卦 summary.
4. **AI card (optional, premium)** — same safety stack as Daily/Q&A: agency language, no medical/financial claims, no fear 大凶 framing.

### 3.3 Explore placement

- Entry lives under Explore as a **secondary** module (after Q&A + 命理學堂).
- First Explore viewport must remain one composition (brand + ask + academy) — 易經 is not hero content.
- Deep link sketch (Phase 3): `northstar://explore/yijing` — not registered until live.

---

## 4. Acceptance checklist for a future Phase 3 story

When replacing this stub, a follow-up story must cover:

- [ ] Three-coin draw producing valid 本卦 (± 之卦)
- [ ] Golden tests for all 64 hexagram IDs + sample changing-line cases
- [ ] Interpretation CMS + optional AI card
- [ ] Soft paywall decision (free draws / day vs premium depth)
- [ ] Analytics without question-text PII
- [ ] Remove `YiJingModule.isPhase3Stub == true` and Explore stub chrome

---

## 5. Current stub contract (NS-52)

| Surface | Behavior |
| --- | --- |
| `YiJingModule.isPhase3Stub` | `true` |
| `YiJingModule.isMvpCriticalPath` | `false` |
| Explore CTA | Opens placeholder sheet/screen; **no** draw |
| Engines / APIs | None |
| Onboarding / tabs | Unaffected — five-tab shell unchanged |
