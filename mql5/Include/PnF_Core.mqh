//+------------------------------------------------------------------+
//|                                                   PnF_Core.mqh   |
//|   Shared PnF logic: enums, structs, column builder, box calc.    |
//|   #include from PnF_Engine.mq5 and PnF_Validation.mq5.          |
//+------------------------------------------------------------------+
#ifndef PNF_CORE_MQH
#define PNF_CORE_MQH

//+------------------------------------------------------------------+
//| Enums                                                            |
//+------------------------------------------------------------------+
enum ENUM_PNF_DIR    { PNF_UP = +1, PNF_DOWN = -1 };

enum ENUM_PNF_METHOD
{
   PNF_TRADITIONAL = 0,   // Traditional (fixed points)
   PNF_PERCENTAGE  = 1,   // Percentage of price
   PNF_ATR         = 2    // ATR-based (volatility)
};

//+------------------------------------------------------------------+
//| Column struct                                                    |
//+------------------------------------------------------------------+
struct PnFColumn
{
   ENUM_PNF_DIR   dir;
   double         topPrice;
   double         bottomPrice;
   datetime       startTime;
};

//+------------------------------------------------------------------+
//| Append column with batch pre-allocation (256 slots).             |
//| Avoids O(n²) from ArrayResize(+1) on every append.              |
//+------------------------------------------------------------------+
void PnF_AppendColumn(PnFColumn &cols[], int &count, const PnFColumn &c)
{
   if(count >= ArraySize(cols))
      ArrayResize(cols, count + 256);
   cols[count++] = c;
}

//+------------------------------------------------------------------+
//| Calculate box price based on selected method.                    |
//|                                                                  |
//| Traditional: boxPrice = paramValue * _Point                      |
//|   paramValue = InpBoxSize (points). E.g. 500 pts on Gold = $5.  |
//|                                                                  |
//| Percentage:  boxPrice = midPrice * paramValue / 100.0            |
//|   paramValue = InpPctBoxSize (%). E.g. 1.0% of $3200 = $32.00 (XAUUSD/EURUSD).  |
//|   midPrice = (highest + lowest) / 2 of the lookback window.      |
//|                                                                  |
//| ATR-based:   boxPrice = ATR(period) rounded to tick              |
//|   paramValue = unused. atrPeriod drives calculation.             |
//|   Falls back to Traditional if ATR handle fails.                 |
//|                                                                  |
//| Sanity: clamps result to >= _Point. Warns if estimated cols >5k. |
//+------------------------------------------------------------------+
double PnF_CalcBoxPrice(ENUM_PNF_METHOD method,
                        double          traditionalPts,
                        double          pctBoxSize,
                        int             atrPeriod,
                        string          symbol,
                        ENUM_TIMEFRAMES tf,
                        const double   &srcHigh[],
                        const double   &srcLow[],
                        int             srcCount)
{
   double boxPrice = 0.0;
   double pt = SymbolInfoDouble(symbol, SYMBOL_POINT);
   if(pt <= 0) pt = _Point;

   switch(method)
   {
      case PNF_TRADITIONAL:
      {
         boxPrice = traditionalPts * pt;
         break;
      }
      case PNF_PERCENTAGE:
      {
         // Mid price from lookback window
         double hi = -DBL_MAX, lo = DBL_MAX;
         for(int i = 0; i < srcCount; i++)
         {
            if(srcHigh[i] > hi) hi = srcHigh[i];
            if(srcLow[i]  < lo) lo = srcLow[i];
         }
         double mid = (hi + lo) * 0.5;
         if(mid <= 0) mid = 1.0;
         boxPrice = mid * pctBoxSize / 100.0;
         // Round to nearest tick
         double tick = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
         if(tick > 0)
            boxPrice = MathRound(boxPrice / tick) * tick;
         PrintFormat("[PnF] Percentage method: mid=%.5f pct=%.4f%% → boxPrice=%.5f",
                     mid, pctBoxSize, boxPrice);
         break;
      }
      case PNF_ATR:
      {
         int handle = iATR(symbol, tf, atrPeriod);
         if(handle == INVALID_HANDLE)
         {
            PrintFormat("[PnF] WARNING: iATR(%s,%s,%d) failed (err=%d). Fallback → Traditional.",
                        symbol, EnumToString(tf), atrPeriod, GetLastError());
            boxPrice = traditionalPts * pt;
            break;
         }
         double atrVal[1];
         // Wait up to 10 ticks for data
         int attempts = 0;
         while(CopyBuffer(handle, 0, 0, 1, atrVal) <= 0 && attempts < 10)
         {
            Sleep(50);
            attempts++;
         }
         IndicatorRelease(handle);
         if(attempts >= 10 || atrVal[0] <= 0)
         {
            PrintFormat("[PnF] WARNING: ATR returned no data after %d attempts. Fallback → Traditional.",
                        attempts);
            boxPrice = traditionalPts * pt;
            break;
         }
         // Round ATR to nearest tick
         double tick = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
         if(tick > 0)
            boxPrice = MathRound(atrVal[0] / tick) * tick;
         else
            boxPrice = MathRound(atrVal[0] / pt) * pt;
         PrintFormat("[PnF] ATR method: ATR(%d)=%.5f → boxPrice=%.5f",
                     atrPeriod, atrVal[0], boxPrice);
         break;
      }
   }

   // --- Sanity checks ---
   if(boxPrice < pt)
   {
      PrintFormat("[PnF] WARNING: boxPrice=%.10f < point=%.10f. Clamped to point.", boxPrice, pt);
      boxPrice = pt;
   }

   return boxPrice;
}

//+------------------------------------------------------------------+
//| Build PnF columns array from raw H/L series.                    |
//| Returns column count. Caller provides pre-sized cols[].          |
//| Works for all 3 methods — boxPrice already computed.             |
//+------------------------------------------------------------------+
int PnF_BuildColumns(PnFColumn &cols[], const double &h[], const double &l[],
                     const datetime &t[], double boxPrice, int reversal)
{
   const int n = ArraySize(h);
   if(n < 2) return 0;

   int count = 0;
   ArrayResize(cols, 256);   // initial pre-alloc

   const double reversalSize = boxPrice * reversal;

   // --- Seed first column ---
   PnFColumn cur;
   if(h[1] - h[0] >= l[0] - l[1])
   {
      cur.dir         = PNF_UP;
      cur.bottomPrice = MathFloor(l[0] / boxPrice) * boxPrice;
      cur.topPrice    = cur.bottomPrice + boxPrice;
   }
   else
   {
      cur.dir         = PNF_DOWN;
      cur.topPrice    = MathCeil(h[0] / boxPrice) * boxPrice;
      cur.bottomPrice = cur.topPrice - boxPrice;
   }
   cur.startTime = t[0];
   PnF_AppendColumn(cols, count, cur);

   // --- Main loop ---
   for(int i = 1; i < n; ++i)
   {
      int ci = count - 1;
      if(cols[ci].dir == PNF_UP)
      {
         if(h[i] >= cols[ci].topPrice + boxPrice)
         {
            int boxes = (int)MathFloor((h[i] - cols[ci].topPrice) / boxPrice);
            cols[ci].topPrice += boxes * boxPrice;
         }
         else if(l[i] <= cols[ci].topPrice - reversalSize)
         {
            PnFColumn next;
            next.dir         = PNF_DOWN;
            next.topPrice    = cols[ci].topPrice - boxPrice;
            int boxes        = (int)MathFloor((next.topPrice - l[i]) / boxPrice) + 1;
            next.bottomPrice = next.topPrice - boxes * boxPrice;
            next.startTime   = t[i];
            PnF_AppendColumn(cols, count, next);
         }
      }
      else
      {
         if(l[i] <= cols[ci].bottomPrice - boxPrice)
         {
            int boxes = (int)MathFloor((cols[ci].bottomPrice - l[i]) / boxPrice);
            cols[ci].bottomPrice -= boxes * boxPrice;
         }
         else if(h[i] >= cols[ci].bottomPrice + reversalSize)
         {
            PnFColumn next;
            next.dir         = PNF_UP;
            next.bottomPrice = cols[ci].bottomPrice + boxPrice;
            int boxes        = (int)MathFloor((h[i] - next.bottomPrice) / boxPrice) + 1;
            next.topPrice    = next.bottomPrice + boxes * boxPrice;
            next.startTime   = t[i];
            PnF_AppendColumn(cols, count, next);
         }
      }
   }

   // Trim to exact size
   ArrayResize(cols, count);

   // --- Warn if too many columns ---
   if(count > 5000)
      PrintFormat("[PnF] WARNING: %d columns generated. Consider increasing BoxSize or reducing lookback.", count);

   return count;
}

#endif // PNF_CORE_MQH
//+------------------------------------------------------------------+
