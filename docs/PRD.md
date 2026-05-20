# PRD — MT5 Point & Figure Chart Extension

> **Loại tài liệu:** Product Requirements Document  
> **Phiên bản:** v1.0 · Draft  
> **Ngày tạo:** 11/05/2026  
> **Owner:** TimingZone  
> **Nền tảng:** MetaTrader 5 / MQL5  
> **Thời gian dự kiến:** 6 tuần  

---

## 1. Vấn đề & Mục tiêu

MetaTrader 5 không hỗ trợ biểu đồ Point & Figure (PnF) natively. Trader phân tích kỹ thuật theo phương pháp PnF buộc phải mở tab ngoài (StockCharts, ProRealTime...) song song với MT5, gây gián đoạn workflow và chậm quyết định giao dịch.

| | Hiện tại | Sau dự án |
|--|----------|-----------|
| **Vấn đề** | Không có PnF trong MT5 → phải dùng 2 nền tảng riêng biệt | — |
| **Mục tiêu** | — | PnF render trực tiếp trong MT5. Chuyển đổi Candle ↔ PnF bằng 1 click hoặc 1 phím tắt |

---

## 2. Người Dùng Mục Tiêu

### Primary — Trader phân tích kỹ thuật dùng MT5
Sử dụng phương pháp Wyckoff, SMC, hoặc phân tích xu hướng dài hạn. Quen với PnF từ StockCharts hoặc các platform chuyên biệt. Cần dữ liệu real-time từ MT5 broker mà không mất công cụ phân tích quen thuộc.

### Secondary — Developer MQL5 tùy chỉnh platform
Muốn embed thêm chart type vào workspace MT5 của client. Cần một template/EA có thể tái sử dụng và cấu hình được.

---

## 3. Yêu Cầu Chức Năng

| ID | Mô tả | Priority |
|----|-------|----------|
| F-01 | Render PnF chart chính xác từ dữ liệu OHLC của MT5, hỗ trợ cài Box Size và Reversal tùy chỉnh | P1 |
| F-02 | Nút switcher `[PnF]` / `[Candle]` hiển thị overlay trên chart, click để toggle template | P1 |
| F-03 | Phím tắt toàn cục: `Ctrl+Shift+P` (PnF) và `Ctrl+Shift+N` (Normal) thông qua AutoHotkey script | P1 |
| F-04 | Template system: lưu/load toàn bộ cấu hình PnF (màu sắc, scale, indicator setting) qua file `.tpl` | P1 |
| F-05 | Vẽ trendline tự động: bullish support line (45°) và bearish resistance line | P2 |
| F-06 | Hiển thị Bullish/Bearish Price Objective từ pattern Double Top / Double Bottom | P2 |
| F-07 | Profile-level switching: lưu toàn bộ workspace PnF thành MT5 Profile, switch qua menu hoặc hotkey | P2 |
| F-08 | Hỗ trợ ATR-based Box Size (tự động tính box size theo volatility của symbol) | P3 |

---

## 4. Yêu Cầu Phi Chức Năng

### Hiệu năng
- Render lại PnF chart trong vòng ≤500ms khi có tick mới
- Không gây lag trên chart chính khi chạy song song EA khác

### Độ ổn định
- Không crash hay memory leak sau 8 giờ chạy liên tục
- Tự phục hồi nếu mất kết nối data feed tạm thời

### Khả năng cấu hình
- Tất cả tham số (Box Size, Reversal, màu X/O, font size) chỉnh qua input panel, không cần sửa code

### Tương thích
- MT5 build 3800+, Windows 10/11
- AutoHotkey v2.x
- Không phụ thuộc thư viện ngoài ngoài MQL5 standard library

---

## 5. Kiến Trúc Kỹ Thuật

| Layer | File | Mô tả |
|-------|------|--------|
| Core | `PnF_Engine.mq5` | Indicator tính toán cột X/O từ OHLC. Output: buffer tọa độ để vẽ |
| UI Layer | `PnF_Toolbar.mq5` | Expert Advisor tạo overlay button `[PnF]` / `[Candle]`, xử lý `CHARTEVENT_OBJECT_CLICK` |
| Template | `PnF_50_2.tpl` | File template MT5 lưu toàn bộ cấu hình. Apply qua `ChartApplyTemplate()` |
| Hotkey | `MT5_Switch.ahk` | AutoHotkey v2 script. `Ctrl+Shift+P/N` gọi template switch |
| Workspace | MT5 Profiles | 2 profiles: `Normal_Trading` và `PnF_Analysis`. Lưu toàn bộ chart layout |

### Cấu trúc thư mục

```
mt5-pnf-chart/
├── CLAUDE.md
├── docs/
│   ├── PRD.md
│   └── validation-log.md
├── mql5/
│   ├── Indicators/
│   │   └── PnF_Engine.mq5
│   ├── Experts/
│   │   └── PnF_Toolbar.mq5
│   └── Scripts/
│       └── PnF_TemplateApply.mq5
├── templates/
│   ├── PnF_50_2.tpl
│   └── Candlestick_Default.tpl
├── hotkey/
│   └── MT5_Switch.ahk
└── tests/
    └── PnF_Validation.mq5
```

---

## 6. Lộ Trình Triển Khai

### Phase 1 — PnF Engine `(Tuần 1–2)` · F-01
Viết và test `PnF_Engine.mq5`. Validate output X/O column so với StockCharts cùng symbol, cùng Box Size. Đảm bảo tính toán chính xác cho cả Traditional và Percentage box method.

### Phase 2 — Template & Toolbar `(Tuần 3)` · F-02, F-04
Tạo `PnF_Toolbar` EA với 2 nút overlay. Lưu `PnF_50_2.tpl` và `Candlestick_Default.tpl`. Test `ChartApplyTemplate()` trên Gold, EURUSD, VN30.

### Phase 3 — Hotkey & Profile `(Tuần 4)` · F-03, F-07
Viết `MT5_Switch.ahk` (AutoHotkey v2). Setup 2 MT5 Profiles. Test workflow end-to-end: `Ctrl+Shift+P` → toàn bộ workspace chuyển sang PnF trong ≤2s.

### Phase 4 — Trendline & Signal `(Tuần 5)` · F-05, F-06
Thêm auto-trendline 45°. Detect pattern Double Top/Bottom. Tính và hiển thị Bullish/Bearish Price Objective như StockCharts (ví dụ: `4950.0 PO`).

### Phase 5 — Polish & ATR Mode `(Tuần 6)` · F-08
Thêm ATR-based Box Size. UI input panel trong indicator settings. Viết hướng dẫn cài đặt. Performance profiling — đảm bảo không lag khi chạy trên 5+ chart đồng thời.

---

## 7. Tiêu Chí Thành Công

| Metric | Target |
|--------|--------|
| Render time per tick | ≤ 500ms |
| Khớp output với StockCharts | 100% |
| Switch Candle ↔ PnF | 1 click hoặc 1 phím tắt |
| Uptime sau 8 giờ | Không crash, không memory leak |

---

## 8. Rủi Ro & Giới Hạn

| Rủi ro | Mức độ | Giải pháp dự phòng |
|--------|--------|---------------------|
| MT5 không expose Profile API → AutoHotkey phải dùng SendKeys không ổn định | Trung bình | Fallback sang manual Profile switch + chỉ dùng Template trong Lớp 2 |
| `ChartApplyTemplate()` reset các EA khác đang chạy trên chart | Trung bình | Lưu danh sách EA active trước khi switch, re-attach sau khi template apply |
| PnF render chậm khi chart có 10,000+ bars lịch sử | Thấp | Giới hạn lookback mặc định 3,000 bars, cho phép user cấu hình |
| AutoHotkey bị Windows Security chặn trong môi trường corporate | Thấp | Hướng dẫn whitelist AHK, hoặc dùng MT5 built-in keyboard shortcut thay thế |

---

## 9. Các Quyết Định Đã Chốt (Không Reopen)

- **Không dùng external DLL** — MT5 broker thường block `.dll` không ký số
- **Không hard-code path** — luôn dùng `TerminalInfoString(TERMINAL_DATA_PATH)`
- **`ChartApplyTemplate()` reset toàn bộ indicator** — đây là giới hạn MT5 API, không workaround
- **AutoHotkey v2** — không tương thích ngược v1 syntax

---

*PRD — MT5 PnF Chart Extension · v1.0 · 11/05/2026*
