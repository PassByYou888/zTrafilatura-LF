program zTrafilatura_Cleaner;
{ ============================================================================
  _1516_zTrafilatura_Cleaner - LCL GUI demo for the zTrafilatura-LF service (App "Trafilatura").
  Form layout is in the paired .lfm; this unit wires behaviour.
  ============================================================================ }
{ delphi}{+}{ UTF8}

uses
  Interfaces, Forms, zTrafilaturaCleaner.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zTrafilatura-LF Offline HTML Cleaner';
  Application.Initialize;
  Application.CreateForm(TfrmTrafilaturaCleaner, frmTrafilaturaCleaner);
  Application.Run;
end.