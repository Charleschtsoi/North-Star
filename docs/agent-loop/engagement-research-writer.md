# Engagement research writer (Cursor Automation)

> **Prefer the daily agent:** [`daily-engagement-research-writer.md`](./daily-engagement-research-writer.md)  
> Prompt: [`.cursor/automations/daily-engagement-research-writer.prompt.md`](../../.cursor/automations/daily-engagement-research-writer.prompt.md)

This page is the earlier weekly-oriented mirror. Use the **daily** prompt for the automation you create.

## What it does

Weekly (or on-demand) Cursor Automation that:

1. Reads the Product Spec + Development Stories board in Notion
2. Researches public engagement / habit / astrology-app patterns
3. Drafts **3–8 new Notion stories** focused on a *positive* daily life-guidance habit loop
4. Appends notes to the Research Brief

It does **not** implement engine tickets (that stays with the existing build/sync loop).

## Ethical framing

“Addictive” here means **healthy ritual**: anticipation, identity, usefulness, curiosity — never fear FOMO, punitive streaks, or infinite feeds. See the Research Brief and the prompt’s charter.

## Create the live automation

Cursor cannot create automations via API from a cloud agent. You must:

1. Open https://cursor.com/automations (or `/automate` locally)
2. Follow the Notion checklist:  
   https://app.notion.com/p/3b57161f12618136b56ae86f21b975fc
3. Paste the full prompt from  
   [`.cursor/automations/engagement-research-writer.prompt.md`](../.cursor/automations/engagement-research-writer.prompt.md)
4. Enable **Notion MCP**, select repo `Charleschtsoi/North-Star` @ `main`
5. Run once manually; paste the automation URL back onto the Notion setup page

## Key Notion links

| Page | URL |
| --- | --- |
| Automation setup | https://app.notion.com/p/3b57161f12618136b56ae86f21b975fc |
| Research brief | https://app.notion.com/p/3b57161f1261810c8d1dd19db0bdb0a2 |
| Development Stories | https://app.notion.com/p/3ab7161f1261800f8c0ed1d6b67b30d0 |
| Product Spec | https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1 |

## Seeded engagement stories (2026-08-07)

Suggested build order after NS-32 / NS-33 / NS-34 / NS-40:

1. NS-63 Identity greeting  
2. NS-60 Morning ritual entry  
3. NS-61 Ethical push cadence  
4. NS-67 合盤 conversation starters  
5. NS-62 Widgets  
6. NS-64 今日一識 micro-lesson  
7. NS-65 Kind welcome-back  
8. NS-66 Evening wind-down (opt-in)
