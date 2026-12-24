unit Trafilatura.Protocol;
{ ============================================================================
  Trafilatura.Protocol - request builders and response parsers for the
  zTrafilatura-LF v1 JSON envelope (trafilatura_lf_service.py, App
  "Trafilatura", protocol v1).

  Envelope (JSON objects, shown here without braces):
      success  ok=true, v=1, api, data, meta
      failure  ok=false, v=1, api, error.code, error.message, meta
  Parsers never raise: a malformed payload fills Ok=False with an error text.
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib, Z.ListEngine,
  Trafilatura.Types, Trafilatura.Json;

function TRAFILATURAWrapRequest(const Params: TZ_JsonObject; Seq: Integer = 0): TZ_JsonObject;
function TRAFILATURABuildParamsRequest(const ParamsJson: TPascalString; Seq: Integer = 0): TZ_JsonObject;
function TRAFILATURABuildUrlRequest(const Url: string; Seq: Integer = 0): TZ_JsonObject; overload;
function TRAFILATURABuildUrlRequest(const Url: string; const ExtraParamsJson: TPascalString; Seq: Integer = 0): TZ_JsonObject; overload;

function TRAFILATURAEnvelopeOk(root: TZ_JsonObject): Boolean;
procedure TRAFILATURAReadError(root: TZ_JsonObject; out Code, Msg: TPascalString);
procedure TRAFILATURAParseBlob(root: TZ_JsonObject; out Blob: TTrafilaturaBlobRef);

function TRAFILATURAParseInfo(root: TZ_JsonObject; const Raw: TPascalString): TTrafilaturaServiceInfo;
function TRAFILATURAParseHealth(root: TZ_JsonObject; const Raw: TPascalString): TTrafilaturaHealth;
function TRAFILATURAParseItems(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TTrafilaturaItemsResult;
function TRAFILATURAParseLinks(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TTrafilaturaLinksResult;
function TRAFILATURAParseFeeds(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TTrafilaturaFeedsResult;
function TRAFILATURAParseHtml2Txt(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TTrafilaturaTextResult;

implementation

{ ---------------------------------------------------------------- builders }

function TRAFILATURAWrapRequest(const Params: TZ_JsonObject; Seq: Integer): TZ_JsonObject;
var
  inner: TZ_JsonString;
  dataObj: TZ_JsonObject;
begin
  Result := TZ_JsonObject.Create;
  Result.I['v'] := TRAFILATURA_PROTOCOL_VERSION;
  Result.I['seq'] := Seq;
  if Params = nil then
    Exit;
  inner := Params.ToJSONString(False);
  dataObj := Result.O['data'];
  if dataObj <> nil then
    dataObj.ParseText(inner, True);
end;

function TRAFILATURAJsonObjectFromText(const Text: TPascalString): TZ_JsonObject;
begin
  Result := TZ_JsonObject.Create;
  if (Text <> '') and (Trim(Text.Text) <> '') then
    try
      Result.ParseText(Text.Text, True);
    except
    end;
end;

function TRAFILATURABuildParamsRequest(const ParamsJson: TPascalString; Seq: Integer): TZ_JsonObject;
begin
  Result := TRAFILATURAWrapRequest(TRAFILATURAJsonObjectFromText(ParamsJson), Seq);
end;

function TRAFILATURABuildUrlRequest(const Url: string; Seq: Integer): TZ_JsonObject;
var
  params: TZ_JsonObject;
begin
  params := TRAFILATURANewObject;
  try
    TRAFILATURASetS(params, 'url', Url);
    Result := TRAFILATURAWrapRequest(params, Seq);
  finally
    DisposeObject(params);
  end;
end;

function TRAFILATURABuildUrlRequest(const Url: string; const ExtraParamsJson: TPascalString; Seq: Integer): TZ_JsonObject;
var
  params: TZ_JsonObject;
begin
  params := TRAFILATURAJsonObjectFromText(ExtraParamsJson);
  try
    TRAFILATURASetS(params, 'url', Url);
    Result := TRAFILATURAWrapRequest(params, Seq);
  finally
    DisposeObject(params);
  end;
end;

{ ---------------------------------------------------------------- envelope }

function TRAFILATURAEnvelopeOk(root: TZ_JsonObject): Boolean;
begin
  Result := (root <> nil) and TRAFILATURAGetB(root, 'ok', False);
end;

procedure TRAFILATURAReadError(root: TZ_JsonObject; out Code, Msg: TPascalString);
var
  err: TZ_JsonObject;
begin
  Code := '';
  Msg := '';
  if root = nil then
    Exit;
  err := TRAFILATURAObj(root, 'error');
  if err <> nil then
    begin
      Code := TRAFILATURAGetS(err, 'code');
      Msg := TRAFILATURAGetS(err, 'message');
      if TRAFILATURAGetS(err, 'detail') <> '' then
        Msg := Msg + ' [' + Copy(TRAFILATURAGetS(err, 'detail').Text, 1, 400) + ']';
    end
  else
    Msg := TRAFILATURAGetS(root, 'message');
end;

procedure TRAFILATURAParseBlob(root: TZ_JsonObject; out Blob: TTrafilaturaBlobRef);
var
  b: TZ_JsonObject;
begin
  Blob.Present := False;
  Blob.Path := '';
  Blob.Name := '';
  Blob.Mime := '';
  Blob.Sha256 := '';
  Blob.Size := 0;
  if root = nil then
    Exit;
  b := TRAFILATURAObj(root, 'blob');
  if b = nil then
    Exit;
  Blob.Path := TRAFILATURAGetS(b, 'path');
  Blob.Name := TRAFILATURAGetS(b, 'name');
  Blob.Mime := TRAFILATURAGetS(b, 'mime');
  Blob.Sha256 := TRAFILATURAGetS(b, 'sha256');
  Blob.Size := TRAFILATURAGetI64(b, 'size', 0);
  Blob.Present := Blob.Path <> '';
end;

{ ---------------------------------------------------------------- parsers }

function TRAFILATURAParseInfo(root: TZ_JsonObject; const Raw: TPascalString): TTrafilaturaServiceInfo;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := TRAFILATURAEnvelopeOk(root);
  if not Result.Ok then
    begin
      TRAFILATURAReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := TRAFILATURAObj(root, 'data');
  Result.Service := TRAFILATURAGetS(data, 'service');
  Result.Version := TRAFILATURAGetS(data, 'version');
  Result.App := TRAFILATURAGetS(data, 'app');
  Result.Endpoint := TRAFILATURAGetS(data, 'endpoint');
  Result.Backend := TRAFILATURAGetS(data, 'backend');
  Result.BackendVersion := TRAFILATURAGetS(data, 'backend_version');
  Result.Python := TRAFILATURAGetS(data, 'python');
  Result.SpoolDir := TRAFILATURAGetS(data, 'spool_dir');
  Result.MaxParallel := TRAFILATURAGetI(data, 'max_parallel', 0);
  Result.Clients := TRAFILATURAGetI(data, 'clients', 0);
end;

function TRAFILATURAParseHealth(root: TZ_JsonObject; const Raw: TPascalString): TTrafilaturaHealth;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := TRAFILATURAEnvelopeOk(root);
  if not Result.Ok then
    begin
      TRAFILATURAReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := TRAFILATURAObj(root, 'data');
  Result.Status := TRAFILATURAGetS(data, 'status');
  Result.BackendReady := TRAFILATURAGetB(data, 'backend_ready', False);
  Result.ActiveJobs := TRAFILATURAGetI(data, 'active_jobs', 0);
  Result.JobsTotal := TRAFILATURAGetI(data, 'jobs_total', 0);
  Result.JobsOk := TRAFILATURAGetI(data, 'jobs_ok', 0);
  Result.JobsFailed := TRAFILATURAGetI(data, 'jobs_failed', 0);
  Result.UptimeS := TRAFILATURAGetF(data, 'uptime_s', 0);
end;

function TRAFILATURAParseItems(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TTrafilaturaItemsResult;
var
  data: TZ_JsonObject;
  arr: TZ_JsonArray;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := TRAFILATURAEnvelopeOk(root);
  if not Result.Ok then
    begin
      TRAFILATURAReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := TRAFILATURAObj(root, 'data');
  Result.ItemsCount := TRAFILATURAGetI(data, 'items_count', 0);
  Result.OkCount := TRAFILATURAGetI(data, 'ok_count', 0);
  Result.ErrorCount := TRAFILATURAGetI(data, 'error_count', 0);
  Result.PagesCrawled := TRAFILATURAGetI(data, 'pages_crawled', 0);
  Result.CloseReason := TRAFILATURAGetS(data, 'close_reason');
  Result.ElapsedMs := TRAFILATURAGetF(data, 'elapsed_ms', 0);
  Result.JobId := TRAFILATURAGetS(data, 'job_id');
  TRAFILATURAParseBlob(data, Result.Blob);
  if data <> nil then
    begin
      arr := TRAFILATURAArr(data, 'items');
      if arr <> nil then
        Result.ItemsJson := TRAFILATURAJsonArrayText(arr);
    end;
end;

function TRAFILATURAParseLinks(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TTrafilaturaLinksResult;
var
  data: TZ_JsonObject;
  arr: TZ_JsonArray;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := TRAFILATURAEnvelopeOk(root);
  if not Result.Ok then
    begin
      TRAFILATURAReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := TRAFILATURAObj(root, 'data');
  Result.LinksCount := TRAFILATURAGetI(data, 'links_count', 0);
  Result.PagesCrawled := TRAFILATURAGetI(data, 'pages_crawled', 0);
  Result.CloseReason := TRAFILATURAGetS(data, 'close_reason');
  Result.ElapsedMs := TRAFILATURAGetF(data, 'elapsed_ms', 0);
  Result.JobId := TRAFILATURAGetS(data, 'job_id');
  TRAFILATURAParseBlob(data, Result.Blob);
  if data <> nil then
    begin
      arr := TRAFILATURAArr(data, 'links');
      if arr <> nil then
        Result.LinksJson := TRAFILATURAJsonArrayText(arr);
    end;
end;

function TRAFILATURAParseFeeds(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TTrafilaturaFeedsResult;
var
  data: TZ_JsonObject;
  arr, larr: TZ_JsonArray;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := TRAFILATURAEnvelopeOk(root);
  if not Result.Ok then
    begin
      TRAFILATURAReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := TRAFILATURAObj(root, 'data');
  Result.FeedsCount := TRAFILATURAGetI(data, 'feeds_count', 0);
  Result.LinksCount := TRAFILATURAGetI(data, 'links_count', 0);
  Result.PagesCrawled := TRAFILATURAGetI(data, 'pages_crawled', 0);
  Result.CloseReason := TRAFILATURAGetS(data, 'close_reason');
  Result.ElapsedMs := TRAFILATURAGetF(data, 'elapsed_ms', 0);
  Result.JobId := TRAFILATURAGetS(data, 'job_id');
  TRAFILATURAParseBlob(data, Result.Blob);
  if data <> nil then
    begin
      arr := TRAFILATURAArr(data, 'feeds');
      if arr <> nil then
        Result.FeedsJson := TRAFILATURAJsonArrayText(arr);
      larr := TRAFILATURAArr(data, 'links');
      if larr <> nil then
        Result.LinksJson := TRAFILATURAJsonArrayText(larr);
    end;
end;

function TRAFILATURAParseHtml2Txt(root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TTrafilaturaTextResult;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := TRAFILATURAEnvelopeOk(root);
  if not Result.Ok then
    begin
      TRAFILATURAReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := TRAFILATURAObj(root, 'data');
  Result.Text := TRAFILATURAGetS(data, 'text');
  Result.TextChars := TRAFILATURAGetI(data, 'text_chars', Length(Result.Text.Text));
  Result.CloseReason := TRAFILATURAGetS(data, 'close_reason');
  Result.ElapsedMs := TRAFILATURAGetF(data, 'elapsed_ms', 0);
  Result.JobId := TRAFILATURAGetS(data, 'job_id');
  TRAFILATURAParseBlob(data, Result.Blob);
end;

end.


