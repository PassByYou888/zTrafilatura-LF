program zTrafilatura_Blob;
{ ============================================================================
  _1517_zTrafilatura_Blob - LCL GUI demo for the zTrafilatura-LF service (App "Trafilatura").
  Form layout is in the paired .lfm; this unit wires behaviour.
  ============================================================================ }
{ delphi}{+}{ UTF8}

uses
  Interfaces, Forms, zTrafilaturaBlob.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zTrafilatura-LF Zero-Copy Viewer';
  Application.Initialize;
  Application.CreateForm(TfrmTrafilaturaBlob, frmTrafilaturaBlob);
  Application.Run;
end.