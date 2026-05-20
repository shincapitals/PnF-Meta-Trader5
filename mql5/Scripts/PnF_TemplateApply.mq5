//+------------------------------------------------------------------+
//|                                            PnF_TemplateApply.mq5 |
//|       Helper script: apply a chart template by filename.        |
//|       Use to debug toolbar / smoke-test template files.         |
//+------------------------------------------------------------------+
#property copyright "TimingZone"
#property version   "1.00"
#property script_show_inputs
#property strict

input string InpTemplate = "PnF_50_2.tpl";   // Template filename in MT5 templates/

void OnStart()
{
   if(!ChartApplyTemplate(0, InpTemplate))
   {
      PrintFormat("[TemplateApply] Failed: err=%d. File phải nằm trong %s\\templates\\",
                  GetLastError(), TerminalInfoString(TERMINAL_DATA_PATH));
      return;
   }
   PrintFormat("[TemplateApply] '%s' applied OK", InpTemplate);
}
//+------------------------------------------------------------------+
