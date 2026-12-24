program zTrafilatura_Compat;
{ ============================================================================
  zTrafilatura_Compat - lightweight Delphi compatibility demo for zTrafilatura-LF.
  One representative flow: ensure service -> Info -> ExtractUrl(save_blob) ->
  zero-copy TTrafilaturaBlobView.  Lazarus/FPC demos 1510-1517 are the main set.
  ============================================================================ }
{$APPTYPE CONSOLE}

uses
  SysUtils,
  Trafilatura.Types, Trafilatura.Facade, Trafilatura.Blob;

var
  F: TTrafilaturaFacade;
  Info: TTrafilaturaServiceInfo;
  R: TTrafilaturaItemsResult;
  V: TTrafilaturaBlobView;
  Base, OkText: string;
begin
  ExitCode := 1;
  Base := '';
  if ParamCount >= 1 then
    Base := ParamStr(1);
  F := TTrafilaturaFacade.Create(Base, TRAFILATURA_DEFAULT_ENDPOINT, True);
  try
    if not F.EnsureService then
      begin
        WriteLn('SERVICE_NOT_READY: ', F.LastMessage.Text);
        Exit;
      end;
    Info := F.Info;
    WriteLn('INFO ok=', Info.Ok, ' ', Info.Summary.Text);
    R := F.ExtractUrl('https://www.gutenberg.org/about/',
      '{"output_format":"markdown","with_metadata":true,"save_blob":true,"blob_format":"text"}');
    WriteLn('EXTRACT ok=', R.Ok, ' ', R.Summary.Text);
    OkText := '';
    if R.Ok and R.Blob.Present then
      begin
        V := TTrafilaturaBlobView.Create;
        try
          if V.OpenRef(R.Blob) and (V.Size > 0) then
            begin
              OkText := V.AsString;
              WriteLn(Format('BLOB mapped=%s size=%d ptr=0x%p chars=%d',
                [BoolToStr(V.IsMapped, True), V.Size, Pointer(V.Data), Length(OkText)]));
            end;
        finally
          V.Free;
        end;
      end;
    if Info.Ok and R.Ok and (Length(OkText) > 0) then
      begin
        WriteLn('DELPHI_COMPAT_OK');
        ExitCode := 0;
      end
    else
      WriteLn('DELPHI_COMPAT_FAILED');
  finally
    F.Free;
  end;
end.

