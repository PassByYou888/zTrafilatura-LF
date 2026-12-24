unit Trafilatura.Client;
{ ============================================================================
  Trafilatura.Client - the Pascal side of the zTrafilatura-LF web text
  extraction service (App "Trafilatura", endpoint ipc:trafilatura).

      Client := TTrafilaturaClient.Create(TRAFILATURA_DEFAULT_ENDPOINT,
                                          TRAFILATURA_SERVICE_APP_NAME);
      try
        if Client.Connect then
          R := Client.ExtractUrl('https://www.gutenberg.org/about/');
      finally
        Client.Free;
      end;

  Transport is the same proven pattern as the other *-LF bridges: a
  process-wide ref-counted LingoFuse mesh, a serialising critical section and
  UTF-8 JSON text carried through string-bytes handles.
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes, SyncObjs,
  {$IFDEF MSWINDOWS}
  {$IFDEF FPC}Windows{$ELSE}Winapi.Windows{$ENDIF},
  {$ENDIF}
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib, Z.ListEngine,
  lingofuse_import, lingofuse_helper,
  Trafilatura.Types, Trafilatura.Json, Trafilatura.Protocol;

type
  TTrafilaturaClient = class(TCore_Object)
  private
    FEndpoint: string;
    FServiceApp: string;
    FLock: TCritical;
    FConnected: Boolean;
    FPreparedAttempt: Boolean;
    FQuiet: Boolean;
    FWarm: Boolean;
    FSeq: Integer;
    FLastError: TPascalString;
    FLastRaw: TPascalString;
    FCallCount: Integer;
    FTimeoutCount: Integer;
    function NextSeq: Integer;
    function CallBytes(const Api: string; const ReqBytes: TBytes; TimeoutMs: UInt64): TPascalString;
  public
    constructor Create(const Endpoint: string = TRAFILATURA_DEFAULT_ENDPOINT;
      const ServiceApp: string = TRAFILATURA_SERVICE_APP_NAME);
    destructor Destroy; override;

    function Connect(SettleMs: Integer = 0): Boolean;
    procedure Sync;
    procedure Disconnect;
    function WaitForApi(const ApiName: string; TimeoutMs: Integer = 15000): Boolean;
    function ServicePresent(TimeoutMs: Integer = 800): Boolean;
    function Ping(TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_INFO_MS): Boolean;

    function CallRaw(const Api: string; Request: TZ_JsonObject;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_FETCH_MS): TPascalString;
    function CallRawText(const Api: string; const RequestJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_FETCH_MS): TPascalString;
    function CallRawParams(const Api: string; const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_FETCH_MS): TPascalString;

    function Info(TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_INFO_MS): TTrafilaturaServiceInfo;
    function Health(TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_INFO_MS): TTrafilaturaHealth;

    { trafilatura.extract: URL, URL list or raw HTML -> main text / markdown / json. }
    function Extract(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_EXTRACT_MS): TTrafilaturaItemsResult;
    function ExtractUrl(const Url: string): TTrafilaturaItemsResult; overload;
    function ExtractUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_EXTRACT_MS): TTrafilaturaItemsResult; overload;

    { trafilatura.metadata: URL / HTML -> title, author, date, sitename, description... }
    function Metadata(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_EXTRACT_MS): TTrafilaturaItemsResult;
    function MetadataUrl(const Url: string): TTrafilaturaItemsResult; overload;
    function MetadataUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_EXTRACT_MS): TTrafilaturaItemsResult; overload;

    { trafilatura.links: all anchors of a page, optionally filtered by substring. }
    function Links(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_EXTRACT_MS): TTrafilaturaLinksResult;
    function LinksUrl(const Url: string): TTrafilaturaLinksResult; overload;
    function LinksUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_EXTRACT_MS): TTrafilaturaLinksResult; overload;

    { trafilatura.feeds: feed autodiscovery from the given URL or HTML. }
    function Feeds(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_EXTRACT_MS): TTrafilaturaFeedsResult;
    function FeedsUrl(const Url: string): TTrafilaturaFeedsResult; overload;
    function FeedsUrl(const Url: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_EXTRACT_MS): TTrafilaturaFeedsResult; overload;

    { trafilatura.html2txt: raw HTML -> plain text without network access. }
    function Html2Txt(const Html: string): TTrafilaturaTextResult; overload;
    function Html2Txt(const Html: string; const ExtraParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_FETCH_MS): TTrafilaturaTextResult; overload;
    function Html2TxtParams(const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_FETCH_MS): TTrafilaturaTextResult;

    function Bye(const Reason: string = 'client done';
      TimeoutMs: UInt64 = TRAFILATURA_TIMEOUT_FAST_MS): Boolean;
    function Shutdown: Boolean;

    property Connected: Boolean read FConnected;
    property Endpoint: string read FEndpoint;
    property ServiceApp: string read FServiceApp;
    property LastError: TPascalString read FLastError;
    property LastRaw: TPascalString read FLastRaw;
    property CallCount: Integer read FCallCount;
    property TimeoutCount: Integer read FTimeoutCount;
  end;

var
  { Process-wide mesh state (shared by every TTrafilaturaClient in this process). }
  TRAFILATURAMeshPrepared: Boolean = False;
  TRAFILATURAMeshRefCount: Integer = 0;

implementation

const
  TRAFILATURA_CONNECT_WAIT_MS = 5000;
  TRAFILATURA_WARM_RETRIES = 24;
  TRAFILATURA_WARM_RETRY_DELAY_MS = 250;

function NowMs64: UInt64;
begin
{$IFDEF MSWINDOWS}
  Result := UInt64(GetTickCount64);
{$ELSE}
  Result := UInt64(Trunc(Now * 86400000));
{$ENDIF}
end;

constructor TTrafilaturaClient.Create(const Endpoint, ServiceApp: string);
begin
  inherited Create;
  FEndpoint := Endpoint;
  FServiceApp := ServiceApp;
  FLock := TCritical.Create;
  FConnected := False;
  FPreparedAttempt := False;
  FQuiet := True;
  FWarm := True;
  FSeq := 0;
  FCallCount := 0;
  FTimeoutCount := 0;
end;

destructor TTrafilaturaClient.Destroy;
begin
  if FConnected or FPreparedAttempt then
    Disconnect;
  DisposeObject(FLock);
  inherited Destroy;
end;

function TTrafilaturaClient.NextSeq: Integer;
begin
  Inc(FSeq);
  Result := FSeq;
end;

function TTrafilaturaClient.Connect(SettleMs: Integer): Boolean;
var
  t0: UInt64;
begin
  FLock.Acquire;
  try
    if FConnected then
      Exit(True);
    if TRAFILATURAMeshPrepared then
      begin
        Inc(TRAFILATURAMeshRefCount);
        FConnected := True;
        FWarm := False;
        Exit(True);
      end;

    LF.Set_Opt_Quiet(FQuiet);
    LF.Set_Opt_Wait_Connection_ReadyOk(False);
    LF.Set_Opt_Wait_Connection_Timeout(TRAFILATURA_CONNECT_WAIT_MS);
    LF.ResetPrepare;
    FPreparedAttempt := True;
    if LF.PrepareClient(FEndpoint, nil) < 0 then
      begin
        FLastError := 'LF_PrepareClient rejected the address: ' + FEndpoint;
        FPreparedAttempt := False;
        Exit(False);
      end;
    if not LF.PrepareDone then
      begin
        FLastError := 'LF_PrepareDone failed (service not running?): ' + FEndpoint;
        try
          LF.ExitMainThread;
        except
        end;
        try
          LF.Shutdown;
        except
        end;
        FPreparedAttempt := False;
        Exit(False);
      end;
    TRAFILATURAMeshPrepared := True;
    TRAFILATURAMeshRefCount := 1;
    if SettleMs > 0 then
      begin
        t0 := NowMs64;
        while (NowMs64 - t0) < UInt64(SettleMs) do
          begin
            LF.Sync;
            Sleep(20);
          end;
      end;
    FConnected := True;
    FWarm := True;
    FLastError := '';
    Result := True;
  finally
    FLock.Release;
  end;
end;

procedure TTrafilaturaClient.Sync;
begin
  if FConnected then
    LF.Sync;
end;

procedure TTrafilaturaClient.Disconnect;
begin
  FLock.Acquire;
  try
    if FConnected or FPreparedAttempt then
      begin
        if TRAFILATURAMeshRefCount > 1 then
          Dec(TRAFILATURAMeshRefCount)
        else
          begin
            try
              LF.ExitMainThread;
              LF.Shutdown;
            except
            end;
            TRAFILATURAMeshPrepared := False;
            TRAFILATURAMeshRefCount := 0;
          end;
        FConnected := False;
        FPreparedAttempt := False;
        FWarm := True;
      end;
  finally
    FLock.Release;
  end;
end;

function SafeCheckApi(const AppName, ApiName: string): Boolean;
var
  a, b: AnsiString;
begin
  a := UTF8Encode(AppName);
  b := UTF8Encode(ApiName);
  Result := lingofuse_import.LF_CheckApi(pansichar(a), pansichar(b)) <> 0;
end;

function TTrafilaturaClient.WaitForApi(const ApiName: string; TimeoutMs: Integer): Boolean;
var
  t0: UInt64;
begin
  Result := False;
  if not Connect then
    Exit;
  t0 := NowMs64;
  repeat
    LF.Sync;
    if SafeCheckApi(FServiceApp, ApiName) then
      Exit(True);
    Sleep(50);
  until (NowMs64 - t0) >= UInt64(TimeoutMs);
end;

function TTrafilaturaClient.ServicePresent(TimeoutMs: Integer): Boolean;
var
  t0: UInt64;
begin
  Result := False;
  if not Connect then
    Exit;
  t0 := NowMs64;
  repeat
    LF.Sync;
    if SafeCheckApi(FServiceApp, TRAFILATURA_API_INFO) then
      Exit(True);
    Sleep(40);
  until (NowMs64 - t0) >= UInt64(TimeoutMs);
end;

function TTrafilaturaClient.Ping(TimeoutMs: UInt64): Boolean;
var
  r: TTrafilaturaServiceInfo;
begin
  r := Info(TimeoutMs);
  Result := r.Ok;
end;

function TTrafilaturaClient.CallBytes(const Api: string; const ReqBytes: TBytes;
  TimeoutMs: UInt64): TPascalString;
var
  hnd, res: LF.TDataHandle;
  resBytes: TBytes;
  attempt, attempts: Integer;
  isLeaving, gotIt: Boolean;
begin
  Result := '';
  if not Connect then
    Exit;

  isLeaving := SameText(Api, TRAFILATURA_API_SHUTDOWN);
  FLock.Acquire;
  try
    Inc(FCallCount);
    if FWarm and (not isLeaving) then
      attempts := TRAFILATURA_WARM_RETRIES
    else
      attempts := 1;
    gotIt := False;
    for attempt := 1 to attempts do
      begin
        if FWarm then
          LF.Sync;
        hnd := LF.TDataHandle.Create(Api);
        try
          hnd.WriteStringBytes(ReqBytes);
          res := LF.CallApp(FServiceApp, hnd, TimeoutMs);
          try
            if (res <> nil) and (res.Handle <> nil) then
              begin
                resBytes := res.ReadStringBytes();
                if Length(resBytes) > 0 then
                  begin
                    Result.Bytes := resBytes;
                    FLastRaw := Result;
                    FLastError := '';
                    gotIt := True;
                  end;
              end;
          finally
            if res <> nil then
              res.Free;
          end;
        finally
          hnd.Free;
        end;
        if gotIt then
          begin
            FWarm := False;
            Break;
          end;
        if attempt < attempts then
          Sleep(TRAFILATURA_WARM_RETRY_DELAY_MS);
      end;
    if not gotIt then
      begin
        Inc(FTimeoutCount);
        FLastError := 'call timed out or service vanished: ' + Api;
      end;
  finally
    FLock.Release;
  end;
end;

function TTrafilaturaClient.CallRawText(const Api: string; const RequestJson: TPascalString;
  TimeoutMs: UInt64): TPascalString;
begin
  Result := CallBytes(Api, RequestJson.Bytes, TimeoutMs);
end;

function TTrafilaturaClient.CallRaw(const Api: string; Request: TZ_JsonObject;
  TimeoutMs: UInt64): TPascalString;
begin
  Result := CallBytes(Api, TRAFILATURAJsonBytes(Request), TimeoutMs);
end;

function TTrafilaturaClient.CallRawParams(const Api: string; const ParamsJson: TPascalString;
  TimeoutMs: UInt64): TPascalString;
var
  req: TZ_JsonObject;
begin
  req := TRAFILATURABuildParamsRequest(ParamsJson, NextSeq);
  try
    Result := CallRaw(Api, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
end;

function TTrafilaturaClient.Info(TimeoutMs: UInt64): TTrafilaturaServiceInfo;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
begin
  req := TRAFILATURANewObject;
  try
    raw := CallRaw(TRAFILATURA_API_INFO, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseInfo(root, raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.Health(TimeoutMs: UInt64): TTrafilaturaHealth;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
begin
  req := TRAFILATURANewObject;
  try
    raw := CallRaw(TRAFILATURA_API_HEALTH, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseHealth(root, raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.Extract(const ParamsJson: TPascalString; TimeoutMs: UInt64): TTrafilaturaItemsResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := TRAFILATURABuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(TRAFILATURA_API_EXTRACT, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseItems(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.ExtractUrl(const Url: string): TTrafilaturaItemsResult;
var
  e: TPascalString;
begin
  e := '';
  Result := ExtractUrl(Url, e, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaClient.ExtractUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TTrafilaturaItemsResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := TRAFILATURABuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(TRAFILATURA_API_EXTRACT, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseItems(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.Metadata(const ParamsJson: TPascalString; TimeoutMs: UInt64): TTrafilaturaItemsResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := TRAFILATURABuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(TRAFILATURA_API_METADATA, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseItems(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.MetadataUrl(const Url: string): TTrafilaturaItemsResult;
var
  e: TPascalString;
begin
  e := '';
  Result := MetadataUrl(Url, e, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaClient.MetadataUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TTrafilaturaItemsResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := TRAFILATURABuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(TRAFILATURA_API_METADATA, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseItems(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.Links(const ParamsJson: TPascalString; TimeoutMs: UInt64): TTrafilaturaLinksResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := TRAFILATURABuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(TRAFILATURA_API_LINKS, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseLinks(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.LinksUrl(const Url: string): TTrafilaturaLinksResult;
var
  e: TPascalString;
begin
  e := '';
  Result := LinksUrl(Url, e, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaClient.LinksUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TTrafilaturaLinksResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := TRAFILATURABuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(TRAFILATURA_API_LINKS, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseLinks(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.Feeds(const ParamsJson: TPascalString; TimeoutMs: UInt64): TTrafilaturaFeedsResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := TRAFILATURABuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(TRAFILATURA_API_FEEDS, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseFeeds(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.FeedsUrl(const Url: string): TTrafilaturaFeedsResult;
var
  e: TPascalString;
begin
  e := '';
  Result := FeedsUrl(Url, e, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaClient.FeedsUrl(const Url: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TTrafilaturaFeedsResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := TRAFILATURABuildUrlRequest(Url, ExtraParamsJson, NextSeq);
  try
    raw := CallRaw(TRAFILATURA_API_FEEDS, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseFeeds(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.Html2Txt(const Html: string): TTrafilaturaTextResult;
var
  e: TPascalString;
begin
  e := '';
  Result := Html2Txt(Html, e, TRAFILATURA_TIMEOUT_FETCH_MS);
end;

function TTrafilaturaClient.Html2Txt(const Html: string; const ExtraParamsJson: TPascalString;
  TimeoutMs: UInt64): TTrafilaturaTextResult;
var
  params: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  req: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  params := TRAFILATURAParseText(ExtraParamsJson);
  if params = nil then
    params := TRAFILATURANewObject;
  try
    TRAFILATURASetS(params, 'html', Html);
    req := TRAFILATURAWrapRequest(params, NextSeq);
    try
      raw := CallRaw(TRAFILATURA_API_HTML2TXT, req, TimeoutMs);
    finally
      DisposeObject(req);
    end;
  finally
    DisposeObject(params);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseHtml2Txt(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.Html2TxtParams(const ParamsJson: TPascalString; TimeoutMs: UInt64): TTrafilaturaTextResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  t0 := NowMs64;
  req := TRAFILATURABuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(TRAFILATURA_API_HTML2TXT, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAParseHtml2Txt(root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.Bye(const Reason: string; TimeoutMs: UInt64): Boolean;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
begin
  Result := False;
  req := TRAFILATURANewObject;
  try
    TRAFILATURASetS(req, 'reason', Reason);
    raw := CallRaw(TRAFILATURA_API_BYE, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAEnvelopeOk(root);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TTrafilaturaClient.Shutdown: Boolean;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
begin
  Result := False;
  req := TRAFILATURANewObject;
  try
    raw := CallRaw(TRAFILATURA_API_SHUTDOWN, req, 5000);
  finally
    DisposeObject(req);
  end;
  root := TRAFILATURAParseText(raw);
  try
    Result := TRAFILATURAEnvelopeOk(root);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

end.

