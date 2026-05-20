//+------------------------------------------------------------------+
//|                                                  PnF_Engine.mq5  |
//|   MT5 Point & Figure Chart Engine — Multi-Method                 |
//|   docs/PRD.md F-01, F-08                                        |
//|   Methods: Traditional, Percentage, ATR-based                    |
//|                                                                  |
//|   Symbol presets (defaults for InpBoxSize / InpPctBoxSize):      |
//|     XAUUSD:  500 pts ($5.00)  | 1.00% | ATR(14) | Rev=3 | M5   |
//|     USOIL:    50 pts ($0.50)  | 0.50% | ATR(14) | Rev=3 | M15  |
//|     EURUSD:   20 pts (20pip)  | 1.00% | ATR(14) | Rev=3 | H1   |
//+------------------------------------------------------------------+
#property copyright "TimingZone"
#property version   "2.00"
#property indicator_chart_window
#property indicator_plots 0

#include <Object.mqh>
#include <PnF_Core.mqh>

// === PnF Method & Parameters ===
input ENUM_PNF_METHOD  InpMethod           = PNF_TRADITIONAL; // Box sizing method
input double           InpBoxSize          = 500.0;           // [Traditional] Box Size (points)
input double           InpPctBoxSize       = 1.0;              // [Percentage] Box Size (% of price)
input int              InpATRPeriod        = 14;              // [ATR] ATR period
input int              InpReversal         = 3;               // Reversal (boxes)
input int              InpMaxBars          = 3000;            // Max source bars to scan
input ENUM_TIMEFRAMES  InpSourceTF         = PERIOD_M5;       // Source timeframe for OHLC

// === Visual ===
input int              InpBoxPxSize        = 16;              // Square box size in pixels (width == height)
input int              InpRightMarginPx    = 80;              // Right margin px (leave room for price scale)
input color            InpColorX           = clrBlack;        // Color column X
input color            InpColorO           = clrRed;          // Color column O
input int              InpFontSize         = 10;              // Font size X/O
input string           InpFontName         = "Consolas";      // Font face
input bool             InpHideCandles      = true;            // Auto-hide candles + time scale
input color            InpBgColor          = clrWhite;        // Chart background
input color            InpGridColor        = clrLightGray;    // Grid color
input color            InpAxisColor        = clrBlack;        // Axis/foreground color
input string           InpObjPrefix        = "pnf_";          // Object prefix (cleanup target)

// === Globals ===
PnFColumn g_columns[];
int       g_columnsCount = 0;
double    g_boxPrice      = 0.0;   // Computed box price for current cycle

// Dirty-flag render cache — skip re-render when columns haven't changed
int    g_lastRenderedCount = 0;
double g_lastRenderedTop   = 0.0;
double g_lastRenderedBot   = 0.0;

// Chart color save/restore state
color  g_savedBull, g_savedBear, g_savedChartUp, g_savedChartDown, g_savedChartLine, g_savedBg, g_savedFg, g_savedGrid;
bool   g_savedShowDate = true;
bool   g_colorsSaved   = false;
bool   g_savedScaleFix = false;
double g_savedFixedMin = 0.0;
double g_savedFixedMax = 0.0;
bool   g_scaleFitted   = false;

//+------------------------------------------------------------------+
int OnInit()
{
   if(InpBoxSize <= 0.0 || InpReversal < 1)
   {
      Print("[PnF] Invalid params: BoxSize must be > 0 and Reversal >= 1");
      return INIT_PARAMETERS_INCORRECT;
   }
   if(InpMethod == PNF_PERCENTAGE && InpPctBoxSize <= 0.0)
   {
      Print("[PnF] Invalid params: PctBoxSize must be > 0 for Percentage method");
      return INIT_PARAMETERS_INCORRECT;
   }
   if(InpMethod == PNF_ATR && InpATRPeriod < 1)
   {
      Print("[PnF] Invalid params: ATRPeriod must be >= 1 for ATR method");
      return INIT_PARAMETERS_INCORRECT;
   }

   string paramStr;
   if(InpMethod == PNF_TRADITIONAL)
      paramStr = StringFormat("%.0fpts", InpBoxSize);
   else if(InpMethod == PNF_PERCENTAGE)
      paramStr = StringFormat("%.2f%%", InpPctBoxSize);
   else
      paramStr = StringFormat("ATR(%d)", InpATRPeriod);

   IndicatorSetString(INDICATOR_SHORTNAME,
                      StringFormat("PnF v2 %s %s x%d",
                                   (InpMethod == PNF_TRADITIONAL) ? "Trad"
                                 : (InpMethod == PNF_PERCENTAGE)  ? "Pct"
                                 : "ATR",
                                   paramStr, InpReversal));
   g_scaleFitted        = false;
   g_lastRenderedCount  = 0;
   g_lastRenderedTop    = 0.0;
   g_lastRenderedBot    = 0.0;

   if(InpHideCandles) HideCandles();
   CleanupObjects();
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   CleanupObjects();
   if(g_colorsSaved) RestoreCandles();
}

//+------------------------------------------------------------------+
//| Re-render on chart zoom/scroll so visible-cols window stays sync |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_CHART_CHANGE && g_columnsCount > 0)
   {
      // Force re-render on zoom/scroll — reset dirty flag
      g_lastRenderedCount = 0;
      RenderColumns();
   }
}

//+------------------------------------------------------------------+
//| Save current chart colors, then force candles to blend into bg.  |
//| Why: PnF should occupy the chart alone — candles muddy the read. |
//+------------------------------------------------------------------+
void HideCandles()
{
   g_savedBull      = (color)ChartGetInteger(0, CHART_COLOR_CANDLE_BULL);
   g_savedBear      = (color)ChartGetInteger(0, CHART_COLOR_CANDLE_BEAR);
   g_savedChartUp   = (color)ChartGetInteger(0, CHART_COLOR_CHART_UP);
   g_savedChartDown = (color)ChartGetInteger(0, CHART_COLOR_CHART_DOWN);
   g_savedChartLine = (color)ChartGetInteger(0, CHART_COLOR_CHART_LINE);
   g_savedBg        = (color)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   g_savedFg        = (color)ChartGetInteger(0, CHART_COLOR_FOREGROUND);
   g_savedGrid      = (color)ChartGetInteger(0, CHART_COLOR_GRID);
   g_colorsSaved    = true;

   ChartSetInteger(0, CHART_COLOR_BACKGROUND,   InpBgColor);
   ChartSetInteger(0, CHART_COLOR_FOREGROUND,   InpAxisColor);
   ChartSetInteger(0, CHART_COLOR_GRID,         InpGridColor);
   ChartSetInteger(0, CHART_COLOR_CANDLE_BULL,  InpBgColor);
   ChartSetInteger(0, CHART_COLOR_CANDLE_BEAR,  InpBgColor);
   ChartSetInteger(0, CHART_COLOR_CHART_UP,     InpBgColor);
   ChartSetInteger(0, CHART_COLOR_CHART_DOWN,   InpBgColor);
   ChartSetInteger(0, CHART_COLOR_CHART_LINE,   InpBgColor);
   ChartSetInteger(0, CHART_SHOW_GRID,          true);
   ChartSetInteger(0, CHART_SHOW_PERIOD_SEP,    false);
   ChartSetInteger(0, CHART_SHOW_OHLC,          false);
   ChartSetInteger(0, CHART_SHOW_VOLUMES,       0);     // 0 = CHART_VOLUME_HIDE
   ChartSetInteger(0, CHART_SHOW_BID_LINE,      false);
   ChartSetInteger(0, CHART_SHOW_ASK_LINE,      false);

   g_savedShowDate = (bool)ChartGetInteger(0, CHART_SHOW_DATE_SCALE);
   ChartSetInteger(0, CHART_SHOW_DATE_SCALE,    false);
}

//+------------------------------------------------------------------+
void RestoreCandles()
{
   ChartSetInteger(0, CHART_COLOR_BACKGROUND,   g_savedBg);
   ChartSetInteger(0, CHART_COLOR_CANDLE_BULL,  g_savedBull);
   ChartSetInteger(0, CHART_COLOR_CANDLE_BEAR,  g_savedBear);
   ChartSetInteger(0, CHART_COLOR_CHART_UP,     g_savedChartUp);
   ChartSetInteger(0, CHART_COLOR_CHART_DOWN,   g_savedChartDown);
   ChartSetInteger(0, CHART_COLOR_CHART_LINE,   g_savedChartLine);
   ChartSetInteger(0, CHART_COLOR_FOREGROUND,   g_savedFg);
   ChartSetInteger(0, CHART_COLOR_GRID,         g_savedGrid);
   ChartSetInteger(0, CHART_SHOW_OHLC,          true);
   ChartSetInteger(0, CHART_SHOW_VOLUMES,       true);
   ChartSetInteger(0, CHART_SHOW_DATE_SCALE,    g_savedShowDate);
   ChartSetInteger(0, CHART_SHOW_PERIOD_SEP,    true);
   g_colorsSaved = false;
   if(g_scaleFitted)
   {
      ChartSetInteger(0, CHART_SCALEFIX,  g_savedScaleFix ? 1 : 0);
      ChartSetDouble(0,  CHART_FIXED_MIN, g_savedFixedMin);
      ChartSetDouble(0,  CHART_FIXED_MAX, g_savedFixedMax);
      g_scaleFitted = false;
   }
}

//+------------------------------------------------------------------+
int OnCalculate(const int        rates_total,
                const int        prev_calculated,
                const datetime  &time[],
                const double    &open[],
                const double    &high[],
                const double    &low[],
                const double    &close[],
                const long      &tick_volume[],
                const long      &volume[],
                const int       &spread[])
{
   if(rates_total < 2) return 0;

   int availBars = Bars(_Symbol, InpSourceTF);
   const int requested = MathMin(InpMaxBars, availBars);
   if(requested < 10)
   {
      PrintFormat("[PnF] Not enough source bars on %s: avail=%d (requested>=10). Open the %s chart once to load history.",
                  EnumToString(InpSourceTF), availBars, EnumToString(InpSourceTF));
      return rates_total;
   }

   double srcHigh[], srcLow[];
   datetime srcTime[];
   ArraySetAsSeries(srcHigh, false);
   ArraySetAsSeries(srcLow,  false);
   ArraySetAsSeries(srcTime, false);

   int gotH = CopyHigh(_Symbol, InpSourceTF, 0, requested, srcHigh);
   int gotL = CopyLow (_Symbol, InpSourceTF, 0, requested, srcLow);
   int gotT = CopyTime(_Symbol, InpSourceTF, 0, requested, srcTime);
   if(gotH <= 0 || gotL <= 0 || gotT <= 0)
   {
      PrintFormat("[PnF] CopyHigh/Low/Time failed: H=%d L=%d T=%d (err=%d)",
                  gotH, gotL, gotT, GetLastError());
      return rates_total;
   }

   // --- Calculate box price using selected method ---
   g_boxPrice = PnF_CalcBoxPrice(InpMethod, InpBoxSize, InpPctBoxSize,
                                  InpATRPeriod, _Symbol, InpSourceTF,
                                  srcHigh, srcLow, gotH);

   // --- Build columns ---
   g_columnsCount = PnF_BuildColumns(g_columns, srcHigh, srcLow, srcTime,
                                      g_boxPrice, InpReversal);

   if(!g_scaleFitted && g_columnsCount > 0)
      AutoFitPriceScale();

   // --- Dirty-flag: only re-render if columns actually changed ---
   bool dirty = (g_columnsCount != g_lastRenderedCount);
   if(!dirty && g_columnsCount > 0)
   {
      dirty = (g_columns[g_columnsCount - 1].topPrice    != g_lastRenderedTop)
           || (g_columns[g_columnsCount - 1].bottomPrice != g_lastRenderedBot);
   }
   if(dirty)
   {
      RenderColumns();
      g_lastRenderedCount = g_columnsCount;
      if(g_columnsCount > 0)
      {
         g_lastRenderedTop = g_columns[g_columnsCount - 1].topPrice;
         g_lastRenderedBot = g_columns[g_columnsCount - 1].bottomPrice;
      }
   }

   // --- Debug log (only when column count changes) ---
   static int s_lastLogged = -1;
   if(g_columnsCount != s_lastLogged)
   {
      if(g_columnsCount == 0)
      {
         Print("[PnF] BuildColumns produced 0 columns — check BoxSize vs symbol point scale.");
      }
      else
      {
         string methodLabel = (InpMethod == PNF_TRADITIONAL) ? "Traditional"
                            : (InpMethod == PNF_PERCENTAGE)  ? "Percentage"
                            : "ATR";
         PrintFormat("[PnF] Method=%s boxPrice=%.5f | Built %d cols. Sampling first 3 and last 3:",
                     methodLabel, g_boxPrice, g_columnsCount);
         int dumpEnd = MathMin(3, g_columnsCount);
         for(int k = 0; k < dumpEnd; ++k)
            PrintFormat("  col[%d] dir=%s bot=%.5f top=%.5f start=%s",
                        k, g_columns[k].dir == PNF_UP ? "X" : "O",
                        g_columns[k].bottomPrice, g_columns[k].topPrice,
                        TimeToString(g_columns[k].startTime, TIME_DATE|TIME_MINUTES));
         int dumpStart = MathMax(dumpEnd, g_columnsCount - 3);
         for(int k = dumpStart; k < g_columnsCount; ++k)
            PrintFormat("  col[%d] dir=%s bot=%.5f top=%.5f start=%s",
                        k, g_columns[k].dir == PNF_UP ? "X" : "O",
                        g_columns[k].bottomPrice, g_columns[k].topPrice,
                        TimeToString(g_columns[k].startTime, TIME_DATE|TIME_MINUTES));
      }
      s_lastLogged = g_columnsCount;
   }
   return rates_total;
}

//+------------------------------------------------------------------+
//| Set CHART_SCALEFIX so 1 box = InpBoxPxSize pixels on init.       |
//| Called once per indicator load; user can zoom freely after.      |
//+------------------------------------------------------------------+
void AutoFitPriceScale()
{
   if(g_columnsCount == 0) return;
   int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
   if(chartW <= 0 || chartH <= 0) return;

   const int targetPx = MathMax(8, InpBoxPxSize);

   // Price range of columns visible at target box size
   int maxCols  = MathMax(1, (chartW - InpRightMarginPx) / targetPx);
   int firstCol = MathMax(0, g_columnsCount - maxCols);

   double pMin = DBL_MAX, pMax = -DBL_MAX;
   for(int i = firstCol; i < g_columnsCount; i++)
   {
      if(g_columns[i].bottomPrice < pMin) pMin = g_columns[i].bottomPrice;
      if(g_columns[i].topPrice    > pMax) pMax = g_columns[i].topPrice;
   }
   if(pMin == DBL_MAX) return;

   // Save original scale state once
   g_savedScaleFix = (bool)ChartGetInteger(0, CHART_SCALEFIX);
   g_savedFixedMin = ChartGetDouble(0, CHART_FIXED_MIN);
   g_savedFixedMax = ChartGetDouble(0, CHART_FIXED_MAX);
   g_scaleFitted   = true;

   // desiredRange: chartH pixels span this many price units
   double desiredRange = (double)chartH * g_boxPrice / (double)targetPx;
   double center = (pMin + pMax) * 0.5;

   ChartSetDouble(0,  CHART_FIXED_MIN, center - desiredRange * 0.5);
   ChartSetDouble(0,  CHART_FIXED_MAX, center + desiredRange * 0.5);
   ChartSetInteger(0, CHART_SCALEFIX, true);
}

//+------------------------------------------------------------------+
//| Render columns as pixel-anchored OBJ_LABEL. Box is square        |
//| (boxPx × boxPx). Latest col pinned to right margin; older cols   |
//| extend left. Vertical position anchored to latest col's median   |
//| price via ChartTimePriceToXY so PnF tracks chart price scale     |
//| at the anchor — but each box height stays fixed in pixels.       |
//+------------------------------------------------------------------+
void RenderColumns()
{
   CleanupObjects();
   if(g_columnsCount == 0) { ChartRedraw(0); return; }

   int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
   if(chartW <= 0 || chartH <= 0) { ChartRedraw(0); return; }

   // Dynamic boxPx: align with current chart price scale so boxes track the Y axis.
   // When user zooms Y axis, boxes grow/shrink accordingly — always square.
   double pHigh = ChartGetDouble(0, CHART_PRICE_MAX);
   double pLow  = ChartGetDouble(0, CHART_PRICE_MIN);
   double visRange = pHigh - pLow;
   int boxPx = (visRange > g_boxPrice)
               ? MathMax(4, (int)MathRound((double)chartH * g_boxPrice / visRange))
               : MathMax(4, InpBoxPxSize);
   int fontSize = MathMax(6, MathMin(InpFontSize, (int)MathRound(boxPx * 0.85)));

   int maxRenderCols = (chartW - InpRightMarginPx) / boxPx;
   if(maxRenderCols < 1) maxRenderCols = 1;
   int firstCol = MathMax(0, g_columnsCount - maxRenderCols);

   const PnFColumn last = g_columns[g_columnsCount - 1];
   double anchorPrice = (last.bottomPrice + last.topPrice) * 0.5;
   int xDummy = 0, yAnchorPx = chartH / 2;
   ChartTimePriceToXY(0, 0, TimeCurrent(), anchorPrice, xDummy, yAnchorPx);
   if(yAnchorPx <= 0 || yAnchorPx >= chartH) yAnchorPx = chartH / 2;

   for(int col = firstCol; col < g_columnsCount; ++col)
   {
      int boxes = (int)MathRound((g_columns[col].topPrice - g_columns[col].bottomPrice) / g_boxPrice);
      if(boxes <= 0) continue;

      int colOffsetFromRight = g_columnsCount - 1 - col;
      int xPx = InpRightMarginPx + colOffsetFromRight * boxPx;
      if(xPx >= chartW) continue;

      bool isX = (g_columns[col].dir == PNF_UP);
      string sym = isX ? "X" : "O";
      color  clr = isX ? InpColorX : InpColorO;

      for(int row = 0; row < boxes; ++row)
      {
         double price = g_columns[col].bottomPrice + (row + 0.5) * g_boxPrice;
         double priceOffsetBoxes = (price - anchorPrice) / g_boxPrice;
         int yPx = yAnchorPx - (int)MathRound(priceOffsetBoxes * boxPx);
         if(yPx < 0 || yPx >= chartH) continue;

         string name = StringFormat("%sbox_%d_%d", InpObjPrefix, col, row);
         if(!ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0))
            continue;
         ObjectSetInteger(0, name, OBJPROP_CORNER,    CORNER_RIGHT_UPPER);
         ObjectSetInteger(0, name, OBJPROP_ANCHOR,    ANCHOR_CENTER);
         ObjectSetInteger(0, name, OBJPROP_XDISTANCE, xPx);
         ObjectSetInteger(0, name, OBJPROP_YDISTANCE, yPx);
         ObjectSetString (0, name, OBJPROP_TEXT,      sym);
         ObjectSetInteger(0, name, OBJPROP_COLOR,     clr);
         ObjectSetInteger(0, name, OBJPROP_FONTSIZE,  fontSize);
         ObjectSetString (0, name, OBJPROP_FONT,      InpFontName);
         ObjectSetInteger(0, name, OBJPROP_BACK,      false);
         ObjectSetInteger(0, name, OBJPROP_SELECTABLE,false);
         ObjectSetInteger(0, name, OBJPROP_HIDDEN,    true);
         ObjectSetInteger(0, name, OBJPROP_ZORDER,    5);
      }
   }
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| Delete only PnF box objects (prefix + "box_"). Why scoped: other |
//| modules (e.g. PnF_Toolbar EA buttons) share the "pnf_" namespace.|
//+------------------------------------------------------------------+
void CleanupObjects()
{
   string scope = InpObjPrefix + "box_";
   int total = ObjectsTotal(0, -1, -1);
   for(int i = total - 1; i >= 0; --i)
   {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, scope) == 0)
         ObjectDelete(0, name);
   }
}
//+------------------------------------------------------------------+
