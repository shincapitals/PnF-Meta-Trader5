# MT5 Point & Figure Chart Extension

Dự án tích hợp biểu đồ Point & Figure vào MetaTrader 5 gồm 3 thành phần: MQL5 indicator engine, Expert Advisor toolbar, và AutoHotkey hotkey switcher.

Tham chiếu: xem `docs/PRD.md` để biết full requirements và roadmap.

---

## Cấu trúc dự án

```
mt5-pnf-chart/
├── CLAUDE.md
├── deploy.ps1                   # PowerShell auto-deploy vào MT5 data path
├── docs/
│   ├── PRD.md
│   ├── tasks.md
│   └── validation-log.md        # so sánh output vs StockCharts
├── mql5/
│   ├── Include/
│   │   └── PnF_Core.mqh         # shared: enums, structs, BuildColumns, CalcBoxPrice
│   ├── Indicators/
│   │   └── PnF_Engine.mq5       # core: tính cột X/O từ OHLC (3 methods)
│   ├── Experts/
│   │   └── PnF_Toolbar.mq5      # overlay button [PnF] / [Candle]
│   └── Scripts/
│       └── PnF_TemplateApply.mq5
├── templates/
│   ├── PnF_50_2.tpl             # Box=50, Reversal=2
│   └── Candlestick_Default.tpl
├── hotkey/
│   └── MT5_Switch.ahk           # AutoHotkey v2
└── tests/
    └── PnF_Validation.mq5       # validation script — dùng PnF_Core.mqh
```

---

## Môi trường & công cụ

- **MQL5**: MetaEditor (MT5 build 3800+) — compile bằng F7 trong MetaEditor
- **AutoHotkey**: v2.x (không tương thích v1)
- **MT5 terminal path**: `C:\Program Files\MetaTrader 5\`
- **Data path**: `%AppData%\MetaQuotes\Terminal\[ID]\`
  - Templates: `...\templates\`
  - Experts: `...\MQL5\Experts\`
  - Indicators: `...\MQL5\Indicators\`
  - Include: `...\MQL5\Include\`

### Deploy

Dùng script tự động:

```powershell
# Deploy tất cả file vào MT5 data path
.\deploy.ps1

# Dry-run (xem file sẽ copy, không copy thật)
.\deploy.ps1 -WhatIf
```

Script tự detect MT5 terminal path, hỗ trợ chọn khi có nhiều terminal.

---

## Quy tắc code MQL5

- **Ngôn ngữ**: MQL5 (không phải MQL4). Cú pháp giống C++ nhưng dùng `OnInit()`, `OnTick()`, `OnChartEvent()`.
- **Tên hàm/biến**: PascalCase cho hàm, camelCase cho biến local, `g_` prefix cho global.
- **Object naming**: tất cả chart object tạo ra phải có prefix `pnf_` (engine) hoặc `pnftb_` (toolbar) để tránh xung đột với EA khác. Ví dụ: `pnf_box_5_3`, `pnftb_btn_switch`.
- **Cleanup bắt buộc**: mọi `ObjectCreate()` phải có `ObjectDelete()` tương ứng trong `OnDeinit()`.
- **Không dùng** `Sleep()` trong `OnTick()` — gây freeze chart.
- **Shared logic bắt buộc**: tất cả logic tính toán PnF (BuildColumns, CalcBoxPrice, enums, structs) **phải nằm trong `PnF_Core.mqh`**. Không duplicate code giữa Engine và Validation. Khi sửa logic → sửa 1 chỗ duy nhất trong mqh.

---

## Logic PnF Engine — 3 Counting Methods

PnF Engine hỗ trợ 3 phương pháp tính Box Size, chọn qua input `InpMethod`:

### Traditional (PNF_TRADITIONAL) — Mặc định

```
boxPrice = InpBoxSize × _Point
```

Box size cố định theo points. Phù hợp khi giá nằm trong range ổn định.

| Symbol | BoxSize (pts) | boxPrice | Ý nghĩa |
|--------|---------------|----------|----------|
| XAUUSD | 500 | $5.00 | Mỗi box = $5 |
| USOIL  | 50  | $0.50 | Mỗi box = $0.50 |
| EURUSD | 20  | 0.00020 | Mỗi box = 20 pips |

### Percentage (PNF_PERCENTAGE)

```
boxPrice = midPrice × InpPctBoxSize / 100
midPrice = (highest + lowest) / 2   (toàn bộ lookback window)
```

Box size tỉ lệ với giá — tự scale khi giá thay đổi lớn. Tính 1 lần per cycle dùng giá trung bình lookback.

| Symbol | PctBoxSize | Ví dụ (mid=$3200) |
|--------|------------|-------------------|
| XAUUSD | 1.00% | $32.00/box |
| USOIL  | 0.50% | $0.35/box (mid=$70) |
| EURUSD | 1.00% | 0.01080 (~108 pips, mid=1.0800) |

### ATR-based (PNF_ATR)

```
boxPrice = iATR(symbol, tf, InpATRPeriod)   // rounded to tick
```

Box size tự điều chỉnh theo volatility hiện tại. Dùng ATR indicator handle, lấy giá trị mới nhất.

- **Fallback**: Nếu iATR() fail (chart mới mở, chưa đủ data) → tự động fallback sang Traditional.
- **ATR Period mặc định**: 14

### Reversal Rule (chung cho cả 3 methods)

```
Cột X (uptrend):  thêm X khi high >= currentHigh + boxPrice
Cột O (downtrend): thêm O khi low  <= currentLow  - boxPrice
Reversal:          chuyển cột khi ngược chiều >= reversal × boxPrice
```

Dữ liệu nguồn: dùng `CopyHigh()` / `CopyLow()` trên timeframe được chọn (mặc định M5).  
KHÔNG dùng `iHigh()`/`iLow()` cũ — deprecated trong MQL5.

---

## Symbol Presets

Bảng cấu hình khuyến nghị cho các symbol target:

| Symbol | Traditional BoxSize | Pct BoxSize | ATR Period | Reversal | Source TF | Ghi chú |
|--------|-------------------|-------------|------------|----------|-----------|---------|
| XAUUSD | 500 pts ($5.00) | 1.00% | 14 | 3 | M5 | Gold — volatility cao, box nhỏ bắt trend tốt |
| USOIL  | 50 pts ($0.50) | 0.50% | 14 | 3 | M15 | WTI Oil — spread rộng hơn, TF cao hơn giảm noise |
| EURUSD | 20 pts (20 pips) | 1.00% | 14 | 3 | H1 | Forex major — ít volatile, cần TF lớn |

**Lưu ý**: Đây là defaults khuyến nghị. User có thể chỉnh tất cả qua input panel.

Validation target: output X/O phải khớp 100% với StockCharts.com cùng symbol, cùng box size (Traditional method). Ghi kết quả vào `docs/validation-log.md`.

---

## Workflow phát triển

### Khi thêm feature mới
1. Cập nhật `docs/PRD.md` nếu thay đổi scope
2. Viết test case trong `tests/PnF_Validation.mq5` trước khi code
3. Implement trong file tương ứng
4. Compile F7 — đảm bảo 0 errors, 0 warnings
5. Deploy bằng `.\deploy.ps1`
6. Test trên XAUUSD, USOIL, và EURUSD trước khi merge

### Khi sửa PnF_Core.mqh
**Ảnh hưởng**: mọi thay đổi trong mqh sẽ ảnh hưởng cả Engine lẫn Validation. Sau khi sửa:
1. Compile lại **cả** `PnF_Engine.mq5` và `PnF_Validation.mq5`
2. Re-validate output vs StockCharts
3. Ghi timestamp và kết quả vào `docs/validation-log.md`

### Khi sửa PnF_Engine.mq5
Test trên cả 3 methods (Traditional, Percentage, ATR) × 3 symbols (XAUUSD, USOIL, EURUSD).

### Khi sửa PnF_Toolbar.mq5
Test cả 2 trường hợp: (1) EA chạy standalone, (2) EA chạy cùng EA giao dịch khác. Đảm bảo không conflict object name.

---

## Các lỗi thường gặp — cách xử lý

| Lỗi | Nguyên nhân | Fix |
|-----|-------------|-----|
| `ChartApplyTemplate()` return false | File .tpl chưa có trong thư mục templates của MT5 | Chạy `.\deploy.ps1` hoặc copy tpl vào `%AppData%\...\templates\` |
| Object không xóa sau khi remove EA | Quên `ObjectDelete()` trong `OnDeinit()` | Thêm cleanup loop xóa tất cả object có prefix `pnf_` |
| PnF render chậm | Lookback quá lớn (>5000 bars) | Giới hạn `g_maxBars = 3000` mặc định |
| AutoHotkey không nhận MT5 | Window title thay đổi theo version | Dùng `WinActivate, ahk_exe terminal64.exe` thay vì title |
| X/O column lệch vs StockCharts | Dùng sai data (Close thay vì High/Low) | PnF tính theo High cho X, Low cho O — không dùng Close |
| iATR() return INVALID_HANDLE | Chart mới mở, chưa đủ history data | Engine tự fallback sang Traditional. Mở chart TF tương ứng 1 lần để load data |
| Percentage box quá nhỏ, triệu cột | PctBoxSize quá thấp cho symbol giá thấp | Tăng PctBoxSize hoặc dùng Traditional. Engine warning khi >5000 cols |
| `#include <PnF_Core.mqh>` not found | File chưa deploy vào MQL5\Include\ | Chạy `.\deploy.ps1` |

---

## Constraints cứng — KHÔNG thay đổi

- Không dùng external DLL trong MQL5 — MT5 broker thường block `.dll` không ký số
- Không hard-code broker server path — dùng `TerminalInfoString(TERMINAL_DATA_PATH)`
- `ChartApplyTemplate()` sẽ reset toàn bộ indicator trên chart — đây là giới hạn của MT5 API, không workaround được
- AutoHotkey v2 script KHÔNG tương thích ngược với v1 syntax
- Logic tính PnF **chỉ nằm trong `PnF_Core.mqh`** — không duplicate

---

## Files cần tham khảo khi làm việc

- Shared PnF logic (enums, structs, BuildColumns, CalcBoxPrice): `mql5/Include/PnF_Core.mqh`
- Indicator engine + rendering: `mql5/Indicators/PnF_Engine.mq5`
- Button overlay + event handling: `mql5/Experts/PnF_Toolbar.mq5`
- Hotkey mapping: `hotkey/MT5_Switch.ahk`
- Kết quả validation: `docs/validation-log.md`
- Deploy script: `deploy.ps1`
