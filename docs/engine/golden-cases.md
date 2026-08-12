# Engine golden cases (NS-21)

Process for adding and updating reference charts with a **domain expert**
(命理顧問 / 紫微老師) so we never silently ship a wrong 命盤.

## Why goldens exist

Product Spec §10 risks: 紫微 engine complexity and school disputes.
The validation suite freezes full-chart snapshots and fails CI with a
path-level `VALIDATION MISMATCH` report when engine output drifts.

## Artifacts

| File | Role |
|------|------|
| `backend/engine/data/ziwei_full_chart_snapshots.json` | ≥24 full 紫微 charts (every star × palace) |
| `backend/engine/data/bazi_reference_charts.json` | ≥20 八字 四柱 cases (NS-09) |
| `backend/engine/validation/` | Diff reporter + loaders |
| `backend/engine/tests/test_engine_validation.py` | Suite wired into CI |

## Adding a new 紫微 golden

1. **Collect birth data** — 西曆 or 農曆, gender, lat/lng, IANA timezone, clock time.
2. **Cast offline** — Domain expert produces an independent 命盤 (or verifies
   against a trusted calculator using **中州派** 四化).
3. **Append birth** — Add a row to `_EXTRA_BIRTHS` in
   `backend/engine/validation/regenerate.py` **or** to
   `bazi_reference_charts.json` if 八字 pillars are also certified.
4. **Regenerate freeze** (from `backend/`):

   ```bash
   python -m engine.validation.regenerate
   ```

5. **Expert review** — Diff the JSON for that `id`. Check at minimum:
   - 命宮 / 身宮 地支
   - 五行局
   - 紫微 + 十四主星 positions
   - MVP 輔星 / 煞星 (左輔右弼文昌文曲天魁天鉞 / 擎羊陀羅火星鈴星地空地劫)
   - 本命四化 (祿權科忌)
   - Major-star 亮度 (廟旺得利平不陷)
6. **Sign-off** — Record reviewer name + date in the PR description
   (and optionally a short note in `stories/completed.md` when landing).
7. **Merge only when green** — `pytest engine/tests/test_engine_validation.py -v`

## Updating goldens after an intentional algorithm fix

1. Open a PR that **only** changes engine code first; CI should fail with
   `VALIDATION MISMATCH [ziwei] …` listing paths.
2. Confirm with domain expert that the new values are correct (not a regression).
3. Re-run `python -m engine.validation.regenerate`.
4. Commit engine + snapshot updates together; never regenerate to “make CI
   green” without expert confirmation.

## Adding a new 八字 golden

1. Append a certified case to `bazi_reference_charts.json` with
   `expected_labels` for year/month/day/hour.
2. Prefer cases that also exercise 真太陽時 edge cities.
3. Run `pytest engine/tests/test_engine_validation.py -k bazi -v`.

## CI behavior

`Backend tests` runs the full pytest suite. Any golden mismatch fails the
job and prints:

```text
VALIDATION MISMATCH [ziwei] <case_id>
  (<n> difference(s))
  stars.紫微.branch_index: expected=1 actual=2
  …
```

A dedicated workflow step also re-runs the validation module with `-vv`
so the report is easy to find in GitHub Actions logs.
