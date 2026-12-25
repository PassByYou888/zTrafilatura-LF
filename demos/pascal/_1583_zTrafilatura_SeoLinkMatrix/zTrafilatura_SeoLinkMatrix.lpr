program zTrafilatura_SeoLinkMatrix;
{ ============================================================================
  _1583_zTrafilatura_SeoLinkMatrix - LCL GUI demo for the zTrafilatura-LF service (ipc:trafilatura).

  Layout lives in zTrafilaturaSeoLinkMatrix.Form.lfm and is paired with zTrafilaturaSeoLinkMatrix.Form.pas.
  ============================================================================ }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zTrafilaturaSeoLinkMatrix.Form;

begin
  Application.Scaled := False;
  Application.Title := '_1583_zTrafilatura_SeoLinkMatrix';
  Application.Initialize;
  Application.CreateForm(TfrmzTrafilaturaSeoLinkMatrix, frmzTrafilaturaSeoLinkMatrix);
  Application.Run;
end.
