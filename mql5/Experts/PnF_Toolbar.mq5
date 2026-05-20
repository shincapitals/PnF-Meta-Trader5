//+------------------------------------------------------------------+
//|                                                  PnF_Toolbar.mq5 |
//|   MT5 PnF Toolbar — overlay [PnF] / [Candle] buttons to toggle   |
//|   chart template. Persists across template switches by being     |
//|   embedded in both target templates.                             |
//|                                                                  |
//|   IMPORTANT: Template files (.tpl) must be deployed into:        |
//|     <TERMINAL_DATA_PATH>\templates\                              |
//|   NOT into <DATA_PATH>\MQL5\templates\ — that path is unused by  |
//|   ChartApplyTemplate. The OnInit log prints DATA_PATH so you     |
//|   know exactly where to drop the .tpl files.                     |
//|                                                                  |
//|   Click won't work if AutoTrading is OFF — toggle with Ctrl+E.   |
//+------------------------------------------------------------------+
#property copyright "TimingZone"
#property version   "1.00"
#property strict

input string  InpTemplatePnF      = "PnF_50_2.tpl";          // PnF template filename
input string  InpTemplateCandle   = "Candlestick_Default.tpl"; // Candle template filename
input int     InpBtnX             = 10;                       // Button X anchor (px from left)
input int     InpBtnY             = 25;                       // Button Y anchor (px from top)
input int     InpBtnW             = 70;                       // Button width px
input int     InpBtnH             = 24;                       // Button height px
input int     InpBtnGap           = 4;                        // Gap between buttons px
input color   InpBtnPnFColor      = clrSteelBlue;
input color   InpBtnCandleColor   = clrDimGray;
input color   InpBtnTextColor     = clrWhite;
input int     InpBtnFontSize      = 9;
input string  InpBtnFontName      = "Tahoma";
input string  InpObjPrefix        = "pnftb_";                 // Toolbar object prefix (distinct from engine "pnf_")

string g_btnPnF;
string g_btnCandle;

//+------------------------------------------------------------------+
int OnInit()
{
   g_btnPnF    = InpObjPrefix + "btn_pnf";
   g_btnCandle = InpObjPrefix + "btn_candle";

   PrintFormat("[Toolbar] OnInit. AutoTrading=%s | TradeAllowed=%s | DLLs=%s",
               (bool)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ? "ON" : "OFF",
               (bool)MQLInfoInteger(MQL_TRADE_ALLOWED) ? "ON" : "OFF",
               (bool)TerminalInfoInteger(TERMINAL_DLLS_ALLOWED) ? "ON" : "OFF");
   PrintFormat("[Toolbar] Templates path -> %s\\templates\\",
               TerminalInfoString(TERMINAL_DATA_PATH));
   PrintFormat("[Toolbar] Looking for: '%s' and '%s'",
               InpTemplatePnF, InpTemplateCandle);

   CleanupButtons();
   CreateButton(g_btnPnF,    "PnF",    InpBtnX,                          InpBtnY, InpBtnPnFColor);
   CreateButton(g_btnCandle, "Candle", InpBtnX + InpBtnW + InpBtnGap,    InpBtnY, InpBtnCandleColor);
   ChartRedraw(0);
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   CleanupButtons();
}

//+------------------------------------------------------------------+
void OnTick() {}

//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id != CHARTEVENT_OBJECT_CLICK) return;
   PrintFormat("[Toolbar] CLICK sparam='%s'", sparam);

   if(sparam == g_btnPnF)
   {
      ObjectSetInteger(0, g_btnPnF, OBJPROP_STATE, false);
      ApplyTemplate(InpTemplatePnF);
   }
   else if(sparam == g_btnCandle)
   {
      ObjectSetInteger(0, g_btnCandle, OBJPROP_STATE, false);
      ApplyTemplate(InpTemplateCandle);
   }
}

//+------------------------------------------------------------------+
void CreateButton(const string name, const string label, int x, int y, color bg)
{
   if(ObjectFind(0, name) >= 0) ObjectDelete(0, name);
   if(!ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0))
   {
      PrintFormat("[Toolbar] ObjectCreate(%s) failed: err=%d", name, GetLastError());
      return;
   }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,  x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,  y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,      InpBtnW);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,      InpBtnH);
   ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
   ObjectSetString (0, name, OBJPROP_TEXT,       label);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,    bg);
   ObjectSetInteger(0, name, OBJPROP_COLOR,      InpBtnTextColor);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, clrBlack);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   InpBtnFontSize);
   ObjectSetString (0, name, OBJPROP_FONT,       InpBtnFontName);
   ObjectSetInteger(0, name, OBJPROP_BACK,       false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER,     10);
}

//+------------------------------------------------------------------+
void ApplyTemplate(const string tplName)
{
   ResetLastError();
   PrintFormat("[Toolbar] Applying template '%s' on chart_id=%d ...", tplName, ChartID());
   if(!ChartApplyTemplate(0, tplName))
   {
      int err = GetLastError();
      PrintFormat("[Toolbar] ChartApplyTemplate('%s') FAILED. err=%d. Drop the .tpl into: %s\\templates\\",
                  tplName, err, TerminalInfoString(TERMINAL_DATA_PATH));
      if(err == 4108) Print("[Toolbar] err 4108 = invalid chart id (rare).");
      if(err == 4060) Print("[Toolbar] err 4060 = function not allowed in current context.");
      if(err == 5004) Print("[Toolbar] err 5004 = cannot open file. Template missing or path wrong.");
      return;
   }
   PrintFormat("[Toolbar] Applied template '%s' OK.", tplName);
}

//+------------------------------------------------------------------+
void CleanupButtons()
{
   int total = ObjectsTotal(0, -1, -1);
   for(int i = total - 1; i >= 0; --i)
   {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, InpObjPrefix) == 0)
         ObjectDelete(0, name);
   }
}
//+------------------------------------------------------------------+
