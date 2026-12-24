program zTrafilatura_Studio;
{ ============================================================================
  _1511_zTrafilatura_Studio - LCL GUI demo for the zTrafilatura-LF service (App "Trafilatura").
  Form layout is in the paired .lfm; this unit wires behaviour.
  ============================================================================ }
{ delphi}{+}{ UTF8}

uses
  Interfaces, Forms, zTrafilaturaStudio.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zTrafilatura-LF Studio';
  Application.Initialize;
  Application.CreateForm(TfrmTrafilaturaStudio, frmTrafilaturaStudio);
  Application.Run;
end.