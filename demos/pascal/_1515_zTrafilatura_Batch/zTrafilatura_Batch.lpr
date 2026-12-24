program zTrafilatura_Batch;
{ ============================================================================
  _1515_zTrafilatura_Batch - LCL GUI demo for the zTrafilatura-LF service (App "Trafilatura").
  Form layout is in the paired .lfm; this unit wires behaviour.
  ============================================================================ }
{ delphi}{+}{ UTF8}

uses
  Interfaces, Forms, zTrafilaturaBatch.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zTrafilatura-LF Batch Desk';
  Application.Initialize;
  Application.CreateForm(TfrmTrafilaturaBatch, frmTrafilaturaBatch);
  Application.Run;
end.