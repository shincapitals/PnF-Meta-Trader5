//+------------------------------------------------------------------+
//|                                              PnF_Validation.mq5  |
//|     Script: dump PnF column sequence to log for manual compare   |
//|              vs StockCharts.com (same symbol, same box size)     |
//|                                                                  |
//|     Supports all 3 methods: Traditional, Percentage, ATR.        |
//|     Uses shared logic from PnF_Core.mqh — single source of truth.|
//+------------------------------------------------------------------+
#property copyright "TimingZone"
#property version   "2.00"
#property script_show_inputs

#include <PnF_Core.mqh>

input ENUM_PNF_METHOD  InpMethod     = PNF_TRADITIONAL; // Box sizing method
input double           InpBoxSize    = 50.0;            // [Traditional] Box Size (points)
input double           InpPctBoxSize = 1.0;             // [Percentage] Box Size (% of price)
input int              InpATRPeriod  = 14;              // [ATR] ATR period
input int              InpReversal   = 2;               // Reversal (boxes)
input int              InpMaxBars    = 3000;            // Lookback bars
input ENUM_TIMEFRAMES  InpSourceTF   = PERIOD_M5;       // Source timeframe

//+------------------------------------------------------------------+
void OnStart()
{
   const int requested = MathMin(InpMaxBars, Bars(_Symbol, InpSourceTF));
   if(requested < 10) { PrintFormat("[Validation] not enough bars: %d", requested); return; }

   double h[], l[]; datetime t[];
   ArraySetAsSeries(h, false); ArraySetAsSeries(l, false); ArraySetAsSeries(t, false);
   if(CopyHigh(_Symbol, InpSourceTF, 0, requested, h) <= 0) { Print("CopyHigh failed"); return; }
   if(CopyLow (_Symbol, InpSourceTF, 0, requested, l) <= 0) { Print("CopyLow failed");  return; }
   if(CopyTime(_Symbol, InpSourceTF, 0, requested, t) <= 0) { Print("CopyTime failed"); return; }

   int gotH = ArraySize(h);

   // Calculate box price using selected method
   double boxPrice = PnF_CalcBoxPrice(InpMethod, InpBoxSize, InpPctBoxSize,
                                       InpATRPeriod, _Symbol, InpSourceTF,
                                       h, l, gotH);

   // Build columns using shared logic
   PnFColumn cols[];
   int count = PnF_BuildColumns(cols, h, l, t, boxPrice, InpReversal);

   // Dump results
   string methodName = (InpMethod == PNF_TRADITIONAL) ? "Traditional"
                      : (InpMethod == PNF_PERCENTAGE)  ? "Percentage"
                      : "ATR";
   PrintFormat("[Validation] Symbol=%s TF=%s Method=%s BoxPrice=%.5f Rev=%d Columns=%d",
               _Symbol, EnumToString(InpSourceTF),
               methodName, boxPrice, InpReversal, count);

   for(int i = 0; i < count; ++i)
   {
      int boxes = (int)MathRound((cols[i].topPrice - cols[i].bottomPrice) / boxPrice);
      PrintFormat("col=%4d dir=%s start=%s bot=%.5f top=%.5f boxes=%d",
                  i, cols[i].dir == PNF_UP ? "X" : "O",
                  TimeToString(cols[i].startTime, TIME_DATE|TIME_MINUTES),
                  cols[i].bottomPrice, cols[i].topPrice, boxes);
   }
}
//+------------------------------------------------------------------+
