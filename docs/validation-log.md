# Validation Log — MT5 PnF Engine vs StockCharts

> Mỗi lần thay đổi logic tính toán trong `mql5/Indicators/PnF_Engine.mq5`, chạy lại validation và ghi entry mới vào đây.

---

## Format entry

```
### YYYY-MM-DD HH:mm — <commit hash hoặc mô tả thay đổi>

- **Symbol:** XAUUSD / EURUSD / ...
- **Timeframe nguồn:** H1
- **Box Size:** 50
- **Reversal:** 2
- **Lookback:** 3000 bars
- **Source ref:** stockcharts.com/h-sc/ui?s=... (link snapshot)
- **% match cột X/O:** xx%
- **Số cột lệch:** n
- **Ghi chú:** ...
```

---

## Entries

<!-- Thêm entry mới ở dưới đây, mới nhất trên cùng -->

### 2026-05-14 — Phase 1 baseline (chưa validate trên MT5)

- **Commit / mô tả:** Initial PnF_Engine.mq5 + PnF_Validation.mq5 (T1.1–T1.5).
- **Symbol:** _pending_ (kế hoạch: XAUUSD, EURUSD)
- **Timeframe nguồn:** H1
- **Box Size:** 50
- **Reversal:** 2
- **Lookback:** 3000 bars
- **Source ref:** _pending_
- **% match cột X/O:** _pending_
- **Số cột lệch:** _pending_
- **Ghi chú:**
  - Code đã viết, **chưa compile F7** trong MetaEditor.
  - Trên máy user, cần:
    1. Copy `mql5/Indicators/PnF_Engine.mq5` → `%AppData%\MetaQuotes\Terminal\<ID>\MQL5\Indicators\`
    2. Copy `tests/PnF_Validation.mq5` → `%AppData%\MetaQuotes\Terminal\<ID>\MQL5\Scripts\`
    3. Mở MetaEditor → F7 compile cả 2 file (target 0 errors / 0 warnings)
    4. Chạy script `PnF_Validation` trên chart XAUUSD H1 → check tab `Experts` log
    5. So sánh output column sequence với StockCharts cùng symbol, box=50, reversal=2
    6. Update entry này với % match thực tế
