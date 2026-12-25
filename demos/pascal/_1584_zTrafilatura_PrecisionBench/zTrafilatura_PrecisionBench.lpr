program zTrafilatura_PrecisionBench;
{ ============================================================================
  _1584_zTrafilatura_PrecisionBench - LCL GUI demo for the zTrafilatura-LF service (ipc:trafilatura).

  Layout lives in zTrafilaturaPrecisionBench.Form.lfm and is paired with zTrafilaturaPrecisionBench.Form.pas.
  ============================================================================ }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zTrafilaturaPrecisionBench.Form;

begin
  Application.Scaled := False;
  Application.Title := '_1584_zTrafilatura_PrecisionBench';
  Application.Initialize;
  Application.CreateForm(TfrmzTrafilaturaPrecisionBench, frmzTrafilaturaPrecisionBench);
  Application.Run;
end.
