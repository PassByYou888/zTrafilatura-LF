# zTrafilatura-LF Pascal Client

Source: `clients\pascal\`. Delphi-compatible units; tested with FPC 3.2.2 and Delphi 37 Win64.

## Units

- `Trafilatura.Types.pas`: constants, endpoint and API names, records `TTrafilaturaServiceInfo`, `TTrafilaturaHealth`, `TTrafilaturaBlobRef`, `TTrafilaturaItemsResult`, `TTrafilaturaLinksResult`, `TTrafilaturaFeedsResult`, `TTrafilaturaTextResult`.
- `Trafilatura.Json.pas`: non-mutating `TZ_JsonObject` helpers and `TrafilaturaJsonArrayText`.
- `Trafilatura.Protocol.pas`: request builders and response parsers for the v1 envelope.
- `Trafilatura.Client.pas`: `TTrafilaturaClient` with `Connect`, `Sync`, `Disconnect`, `ServicePresent`, `WaitForApi`, `Ping`, `CallRaw`, `CallRawText`, `CallRawParams`, `Info`, `Health`, `Extract`, `ExtractUrl`, `Metadata`, `MetadataUrl`, `Links`, `LinksUrl`, `Feeds`, `FeedsUrl`, `Html2Txt`, `Html2TxtParams`, `Bye`, `Shutdown`.
- `Trafilatura.Blob.pas`: `TTrafilaturaBlobView`; on Windows uses `CreateFileW`, `GetFileSize`, `CreateFileMappingW` and `MapViewOfFile`, exposing a read-only `PByte` view; other platforms fall back to a memory buffer.
- `Trafilatura.Service.Manager.pas`: `TTrafilaturaServiceManager` finds `trafilatura_lf_service.py` and Python, starts the service with `TShellRunner`, waits for readiness.
- `Trafilatura.Facade.pas`: `TTrafilaturaFacade` convenience layer with auto-start.
- `lf\lingofuse_import.pas`, `lf\lingofuse_helper.pas`: LingoFuse Pascal bindings (MIT, unmodified).

## Minimal example

```pascal
uses Trafilatura.Facade, Trafilatura.Types, Trafilatura.Blob;

var
  F: TTrafilaturaFacade;
  R: TTrafilaturaItemsResult;
  V: TTrafilaturaBlobView;
begin
  F := TTrafilaturaFacade.Create('', TRAFILATURA_DEFAULT_ENDPOINT, True);
  try
    if F.EnsureService then
      R := F.ExtractUrl('https://www.gutenberg.org/about/');
    if R.Ok then
      WriteLn(R.ItemsJson.Text);
    if R.Ok and R.Blob.Present then
      begin
        V := TTrafilaturaBlobView.Create;
        try
          if V.OpenRef(R.Blob) then
            WriteLn(Format('mapped %d bytes at 0x%p', [V.Size, Pointer(V.Data)]));
        finally
          V.Free;
        end;
      end;
  finally
    F.Free;
  end;
end;
```

## URL helpers and extra parameters

`ExtractUrl`, `MetadataUrl`, `LinksUrl`, `FeedsUrl` and `Html2Txt` have one-argument overloads for default options, and overloads taking `ExtraParamsJson: TPascalString`:

```pascal
R := F.ExtractUrl(url, TPascalString('{"output_format":"markdown","with_metadata":true,"save_blob":true,"blob_format":"text"}'));
L := F.LinksUrl(url, TPascalString('{"pattern":"tag/","same_domain":true}'));
```

Constant string literals do not implicitly convert to `TPascalString` in FPC for `const` parameters; wrap JSON strings with `TPascalString(...)` or use a `TPascalString` variable.

## Service discovery

`EnsureService` first probes `ipc:trafilatura`. If absent and auto-start is enabled, it searches for `trafilatura_lf_service.py` in the executable directory and up to six parent directories, then `TRAFILATURA_LF_ROOT`. Python discovery order: `TRAFILATURA_LF_PYTHON`, `SystemDrive\Python314` down to `Python311`, repository `venv`, `.venv`, and `envs\trafilatura\Scripts\python.exe`.

## Blob reading

```pascal
if V.OpenRef(R.Blob) then
  begin
    // V.Data and V.Size point at read-only mapped memory
    // V.AsString copies into a Pascal string only when explicitly requested
  end;
```

## Result records

Every result record has `Ok`, `ErrorCode`, `ErrorMessage`, `RawJSON`, `WallMs` and a `Summary` helper. `TTrafilaturaItemsResult` adds `ItemsJson`, `ItemsCount`, `OkCount`, `ErrorCount`, `PagesCrawled`, `Blob`, `CloseReason`, `ElapsedMs`, `JobId`. Links and feeds expose their JSON arrays and counts. `TTrafilaturaTextResult` exposes `Text` and `TextChars`.

## Compilation notes

- The units use `{$IFDEF FPC}{$MODE DELPHI}{$ENDIF}` and compile in both FPC and Delphi.
- Z core units are required at compile time and are not distributed here.
- The Delphi demo `1518` exercises the same units with `dcc64`; the main demo set uses Lazarus/FPC.