program zTrafilatura_ArticleDossier;
{ ============================================================================
  _1581_zTrafilatura_ArticleDossier - LCL GUI demo for the zTrafilatura-LF service (ipc:trafilatura).

  Layout lives in zTrafilaturaArticleDossier.Form.lfm and is paired with zTrafilaturaArticleDossier.Form.pas.
  ============================================================================ }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zTrafilaturaArticleDossier.Form;

begin
  Application.Scaled := False;
  Application.Title := '_1581_zTrafilatura_ArticleDossier';
  Application.Initialize;
  Application.CreateForm(TfrmzTrafilaturaArticleDossier, frmzTrafilaturaArticleDossier);
  Application.Run;
end.
