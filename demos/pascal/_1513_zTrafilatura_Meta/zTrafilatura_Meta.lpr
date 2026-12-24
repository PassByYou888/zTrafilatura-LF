program zTrafilatura_Meta;
{ ============================================================================
  _1513_zTrafilatura_Meta - LCL GUI demo for the zTrafilatura-LF service (App "Trafilatura").
  Form layout is in the paired .lfm; this unit wires behaviour.
  ============================================================================ }
{ delphi}{+}{ UTF8}

uses
  Interfaces, Forms, zTrafilaturaMeta.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zTrafilatura-LF Metadata Inspector';
  Application.Initialize;
  Application.CreateForm(TfrmTrafilaturaMeta, frmTrafilaturaMeta);
  Application.Run;
end.