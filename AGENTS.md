# AGENTS.md — 北辰 (North Star)

Agent-facing guide for coding automation on this repository.  
Humans: start with [`README.md`](README.md). Product SoT: Notion Product Spec + Stories DB.

## Project snapshot

- **Product:** Dual-core Traditional Chinese astrology — **八字** + **紫微斗數**
- **Client:** Swift / SwiftUI (iOS 16+), Combine + SwiftData — **not** React Native
- **Backend:** Python 3.12+ FastAPI under `backend/`; engines in `backend/engine/`
- **Brand:** In-app name is **北辰**. UI copy defaults to **繁體中文** (Traditional Chinese), English secondary
- **Visual:** 水墨 — 墨黑 / 硃紅 / gold / parchment (not indigo/purple)

## Architecture skills (required)

These principles govern every story implementation. Prefer them over speculative “future-proofing.”

1. **Simplest end-to-end first**  
   Choose the simplest implementation that fully meets the current story’s acceptance criteria. Avoid speculative abstractions, premature configuration surfaces, and unnecessary indirection. Grow from a working vertical slice.

2. **No compatibility layers for obsolete paths**  
   Do not preserve backward compatibility by default. When replacing behavior, **remove** obsolete paths instead of adding fallbacks, shims, dual code paths, or migration glue “just in case.”

3. **Layered growth, always ship a working product**  
   Start from the smallest version that works end to end. Add each new capability on top of a product that already works. Never trade a working product for unfinished complexity.

4. **Modular concerns**  
   Keep components modular and concerns clearly separated (calendar/stem-branch vs 八字 vs 紫微 vs AI interpretation vs SwiftUI presentation). Engines stay deterministic; LLMs translate JSON — they never recompute 干支 / 星曜 placements.

5. **Prefer established project dependencies**  
   Lean on packages already listed in `backend/requirements.txt` / the iOS project before writing a custom implementation or adding a new dependency. Do not assume a library lacks a capability without checking its docs and types. Prefer well-maintained libraries when they reduce overall complexity.

6. **Long-term decisions, not stopgaps**  
   Make architectural choices that can last. Reject temporary hacks that are “meant to be replaced later” when a clean, simple path exists now.

## Daily automation conventions

- One story per run (`stories/tracker.json` → `current_story`).
- Notion Stories DB is the requirements SoT; sync into `stories/backlog.json` and log diffs in `stories/sync.md`.
- Modify only files listed (or clearly inferred) for the active story; park extras in `stories/ideas.md`.
- Tests must cover every acceptance criterion before merge to `main`.
- Use `python3` in this environment; engine tests: `cd backend && python3 -m pytest engine/tests/ -v`; app/API tests: `cd backend && python3 -m pytest app/tests/ tests/ -v`.

## Where things live

| Concern | Path |
| --- | --- |
| 八字 / 紫微 engines | `backend/engine/` |
| FastAPI app, AI agents | `backend/app/` |
| SwiftUI client | `ios/NorthStar/` |
| Story tracker | `stories/` |
| Cursor project rules | `.cursor/rules/` |

## Security & product ethics (short)

- Never commit secrets, tokens, or real user birth data fixtures with PII.
- AI copy: agency language, no fear/illness/death fortune-telling, finite sessions (see NS-40 / NS-51).
- Wellness framing for App Store — not superstition marketplace language.
