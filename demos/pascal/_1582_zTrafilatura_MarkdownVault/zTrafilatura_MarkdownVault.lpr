program zTrafilatura_MarkdownVault;
{ ============================================================================
  _1582_zTrafilatura_MarkdownVault - LCL GUI demo for the zTrafilatura-LF service (ipc:trafilatura).

  Layout lives in zTrafilaturaMarkdownVault.Form.lfm and is paired with zTrafilaturaMarkdownVault.Form.pas.
  ============================================================================ }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zTrafilaturaMarkdownVault.Form;

begin
  Application.Scaled := False;
  Application.Title := '_1582_zTrafilatura_MarkdownVault';
  Application.Initialize;
  Application.CreateForm(TfrmzTrafilaturaMarkdownVault, frmzTrafilaturaMarkdownVault);
  Application.Run;
end.
