unit Trafilatura.Types;
{ ============================================================================
  Trafilatura.Types - value types shared by every unit of the zTrafilatura-LF
  Pascal interface (App "Trafilatura", endpoint ipc:trafilatura, protocol v1,
  Trafilatura backend).

  Nothing here knows about LingoFuse, JSON or a GUI, so the unit compiles
  unchanged under Delphi and FPC/Lazarus.
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings;

const
  TRAFILATURA_DEFAULT_ENDPOINT   = 'ipc:trafilatura';
  TRAFILATURA_SERVICE_APP_NAME   = 'Trafilatura';
  TRAFILATURA_PROTOCOL_VERSION   = 1;
  TRAFILATURA_SERVICE_VERSION    = '0.1.0';

  TRAFILATURA_API_INFO     = 'trafilatura.info';
  TRAFILATURA_API_HEALTH   = 'trafilatura.health';
  TRAFILATURA_API_PING     = 'trafilatura.ping';
  TRAFILATURA_API_EXTRACT  = 'trafilatura.extract';
  TRAFILATURA_API_METADATA = 'trafilatura.metadata';
  TRAFILATURA_API_LINKS    = 'trafilatura.links';
  TRAFILATURA_API_FEEDS    = 'trafilatura.feeds';
  TRAFILATURA_API_HTML2TXT = 'trafilatura.html2txt';
  TRAFILATURA_API_BYE      = 'trafilatura.bye';
  TRAFILATURA_API_SHUTDOWN = 'trafilatura.shutdown';

  TRAFILATURA_TIMEOUT_FAST_MS    = 15000;
  TRAFILATURA_TIMEOUT_INFO_MS    = 15000;
  TRAFILATURA_TIMEOUT_FETCH_MS   = 90000;
  TRAFILATURA_TIMEOUT_EXTRACT_MS = 180000;
  TRAFILATURA_TIMEOUT_STARTUP_MS = 60000;

  TRAFILATURA_EXIT_NOT_READY = 3;

type
  TTrafilaturaBlobRef = record
    Present: Boolean;
    Path: TPascalString;
    Name: TPascalString;
    Mime: TPascalString;
    Sha256: TPascalString;
    Size: Int64;
    function Summary: TPascalString;
  end;

  TTrafilaturaServiceInfo = record
    Ok: Boolean;
    Service: TPascalString;
    Version: TPascalString;
    App: TPascalString;
    Endpoint: TPascalString;
    Backend: TPascalString;
    BackendVersion: TPascalString;
    Python: TPascalString;
    SpoolDir: TPascalString;
    MaxParallel: Integer;
    Clients: Integer;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  TTrafilaturaHealth = record
    Ok: Boolean;
    Status: TPascalString;
    BackendReady: Boolean;
    ActiveJobs: Integer;
    JobsTotal: Integer;
    JobsOk: Integer;
    JobsFailed: Integer;
    UptimeS: Double;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  TTrafilaturaBoolResult = record
    Ok: Boolean;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
  end;

  { Used by trafilatura.extract and trafilatura.metadata. }
  TTrafilaturaItemsResult = record
    Ok: Boolean;
    ItemsJson: TPascalString;   { JSON array text; empty when save_blob=true }
    ItemsCount: Integer;
    OkCount: Integer;
    ErrorCount: Integer;
    PagesCrawled: Integer;
    Blob: TTrafilaturaBlobRef;
    CloseReason: TPascalString;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  TTrafilaturaLinksResult = record
    Ok: Boolean;
    LinksJson: TPascalString;   { JSON array text; empty when save_blob=true }
    LinksCount: Integer;
    PagesCrawled: Integer;
    Blob: TTrafilaturaBlobRef;
    CloseReason: TPascalString;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  TTrafilaturaFeedsResult = record
    Ok: Boolean;
    FeedsJson: TPascalString;   { JSON array of feed URLs }
    FeedsCount: Integer;
    LinksJson: TPascalString;   { JSON array of page links }
    LinksCount: Integer;
    PagesCrawled: Integer;
    Blob: TTrafilaturaBlobRef;
    CloseReason: TPascalString;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  TTrafilaturaTextResult = record
    Ok: Boolean;
    Text: TPascalString;
    TextChars: Integer;
    Blob: TTrafilaturaBlobRef;
    CloseReason: TPascalString;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

implementation

function TTrafilaturaBlobRef.Summary: TPascalString;
begin
  if not Present then
    Exit('(no blob)');
  Result := 'blob ' + Name + '  ' + IntToStr(Size) + ' bytes  sha256=' + Copy(Sha256.Text, 1, 12) + '...';
end;

function TTrafilaturaServiceInfo.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'INFO FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'zTrafilatura-LF ' + Version + '  app=' + App + '  backend=' + Backend + ' ' + BackendVersion +
    '  endpoint=' + Endpoint + '  max_parallel=' + IntToStr(MaxParallel);
end;

function TTrafilaturaHealth.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'HEALTH FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'status=' + Status + ' backend_ready=' + BoolToStr(BackendReady, True) +
    ' active=' + IntToStr(ActiveJobs) + ' jobs=' + IntToStr(JobsTotal) +
    ' ok=' + IntToStr(JobsOk) + ' failed=' + IntToStr(JobsFailed) +
    ' uptime=' + FormatFloat('0.0', UptimeS) + 's';
end;

function TTrafilaturaItemsResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'ITEMS FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'items=' + IntToStr(ItemsCount) + '  ok=' + IntToStr(OkCount) +
    '  pages=' + IntToStr(PagesCrawled) +
    '  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

function TTrafilaturaLinksResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'LINKS FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'links=' + IntToStr(LinksCount) + '  pages=' + IntToStr(PagesCrawled) +
    '  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

function TTrafilaturaFeedsResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'FEEDS FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'feeds=' + IntToStr(FeedsCount) + '  links=' + IntToStr(LinksCount) +
    '  pages=' + IntToStr(PagesCrawled) +
    '  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

function TTrafilaturaTextResult.Summary: TPascalString;
begin
  if not Ok then
    begin
      Result := 'HTML2TXT FAILED: ' + ErrorCode + ': ' + ErrorMessage;
      Exit;
    end;
  Result := 'text=' + IntToStr(TextChars) + ' chars  (' + FormatFloat('0.00', WallMs / 1000.0) + 's wall)';
  if Blob.Present then
    Result := Result + '  ' + Blob.Summary;
end;

end.