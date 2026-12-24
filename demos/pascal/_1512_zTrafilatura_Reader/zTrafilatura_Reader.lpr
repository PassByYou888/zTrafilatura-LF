program zTrafilatura_Reader;
{ ============================================================================
  _1512_zTrafilatura_Reader - LCL GUI demo for the zTrafilatura-LF service (App "Trafilatura").
  Form layout is in the paired .lfm; this unit wires behaviour.
  ============================================================================ }
{ delphi}{+}{ UTF8}

uses
  Interfaces, Forms, zTrafilaturaReader.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zTrafilatura-LF Reader';
  Application.Initialize;
  Application.CreateForm(TfrmTrafilaturaReader, frmTrafilaturaReader);
  Application.Run;
end.