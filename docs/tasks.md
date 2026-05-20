# Task Backlog — MT5 PnF Chart

> Snapshot exported 2026-05-15 (cuối ngày). Master backlog cho dự án 6 tuần theo `docs/PRD.md`.
> Trạng thái: ✅ completed · ⏳ pending · 🔄 in_progress

---

## Phase 0 — Bootstrap

- ✅ **T0.1** — Tạo folder structure (`docs/`, `mql5/{Indicators,Experts,Scripts}/`, `templates/`, `hotkey/`, `tests/`)
- ✅ **T0.2** — Move `PRD.md` → `docs/PRD.md`
- ✅ **T0.3** — Tạo `docs/validation-log.md` với template header

## Phase 1 — PnF Engine (Tuần 1–2) · F-01

- ✅ **T1.1** — Skeleton `PnF_Engine.mq5` (OnInit / OnCalculate / OnDeinit)
- ✅ **T1.2** — Core X/O column logic từ `CopyHigh`/`CopyLow`
- ✅ **T1.3** — Reversal rule `>= reversal * boxSize`
- ✅ **T1.4** — Input params (BoxSize, Reversal, MaxBars, SourceTF)
- ✅ **T1.5** — Tạo `tests/PnF_Validation.mq5`
- ✅ **T1.6** — Ghi validation log baseline (status _pending validation on MT5_)
- ✅ **T1.7** — Clean display: hide candles + tune box size cho gold ($5/box)
- ✅ **T1.8** — StockCharts-style UI (BG trắng, X đen, O đỏ) + month markers _(sau bỏ ở T1.10)_
- ✅ **T1.9** — Traditional method, Reversal=3 default, square aspect attempt
- ✅ **T1.10** — Strip month markers + hide date scale + revert `CHART_SCALEFIX_11`
- ✅ **T1.11** — Fix X/O overlap qua `iTime()` bar-shift anchor + auto-cap render theo visibleBars
- ⏳ **T1.12** — Validate output PnF vs StockCharts XAUUSD (cần MT5 terminal)
- ✅ **T1.14** — Dynamic boxPx từ price scale + AutoFitPriceScale() + fix volume hide

## Phase 2 — Template & Toolbar (Tuần 3) · F-02, F-04

- ✅ **T2.1** — `PnF_Toolbar.mq5` overlay button `[PnF]`/`[Candle]` (prefix `pnftb_`)
- ✅ **T2.2** — `CHARTEVENT_OBJECT_CLICK` → `ChartApplyTemplate()`
- ✅ **T2.3** — Cleanup tất cả `pnftb_*` objects + scope engine cleanup về `pnf_box_*`
- ✅ **T2.4** — `templates/PnF_50_2.tpl` + `templates/Candlestick_Default.tpl` (embed Toolbar EA)
- ✅ **T2.5** — `Scripts/PnF_TemplateApply.mq5` helper
- ⏳ **T2.6** — Test apply template trên XAUUSD, EURUSD, VN30 (cần MT5)

## Phase 3 — Hotkey & Profile (Tuần 4) · F-03, F-07

- ⏳ **T3.1** — `hotkey/MT5_Switch.ahk` AHK v2, `Ctrl+Shift+P/N`
- ⏳ **T3.2** — `WinActivate ahk_exe terminal64.exe`
- ⏳ **T3.3** — Setup 2 MT5 Profile: `Normal_Trading`, `PnF_Analysis`
- ⏳ **T3.4** — Test end-to-end switch ≤2s

## Phase 4 — Trendline & Signal (Tuần 5) · F-05, F-06

- ⏳ **T4.1** — Auto-trendline 45° (bullish support + bearish resistance)
- ⏳ **T4.2** — Detect Double Top / Double Bottom
- ⏳ **T4.3** — Bullish/Bearish Price Objective (format `4950.0 PO`)

## Phase 5 — Polish & ATR Mode (Tuần 6) · F-08

- ⏳ **T5.1** — ATR-based Box Size auto theo volatility
- ⏳ **T5.2** — Input panel UI cho mọi tham số
- ⏳ **T5.3** — Perf profile 5+ chart đồng thời (≤500ms/tick)
- ⏳ **T5.4** — Stability test 8h liên tục (no crash, no leak)
- ⏳ **T5.5** — README install guide vào `%AppData%\MetaQuotes\Terminal\<ID>\`

---

## Tóm tắt tiến độ

| Phase | Tasks | Done | Pending |
|---|---|---|---|
| 0 | 3 | 3 | 0 |
| 1 | 13 | 12 | 1 |
| 2 | 6 | 5 | 1 |
| 3 | 4 | 0 | 4 |
| 4 | 3 | 0 | 3 |
| 5 | 5 | 0 | 5 |
| **Total** | **34** | **20** | **14** |

**Tiến độ hôm nay (2026-05-15):**
- Hoàn thành Phase 1 (T1.7 → T1.11): polish UI engine, fix overlap, strip month markers
- Hoàn thành Phase 2 code (T2.1 → T2.5): Toolbar EA + 2 templates + helper script
- T1.14: Fix dynamic boxPx (align với price scale), AutoFitPriceScale, volume hide
- Pending xác nhận: T1.12 (validate vs StockCharts), T2.6 (test template trên MT5)

**Next up:** Phase 3 — AutoHotkey v2 script + MT5 Profiles
