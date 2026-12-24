program zTrafilatura_LinkFeed;
{ ============================================================================
  _1514_zTrafilatura_LinkFeed - LCL GUI demo for the zTrafilatura-LF service (App "Trafilatura").
  Form layout is in the paired .lfm; this unit wires behaviour.
  ============================================================================ }
{ delphi}{+}{ UTF8}

uses
  Interfaces, Forms, zTrafilaturaLinkFeed.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zTrafilatura-LF Link & Feed Finder';
  Application.Initialize;
  Application.CreateForm(TfrmTrafilaturaLinkFeed, frmTrafilaturaLinkFeed);
  Application.Run;
end.