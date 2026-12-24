unit Trafilatura.Facade;
{ ============================================================================
  Trafilatura.Facade - the smallest entry point for Pascal callers of
  zTrafilatura-LF.

      F := TTrafilaturaFacade.Create(ExeDir, TRAFILATURA_DEFAULT_ENDPOINT, True);
      try
        if not F.EnsureService then Halt(1);
        R := F.ExtractUrl('https://www.gutenberg.org/about/');
        if R.Ok then WriteLn(R.ItemsJson.Text);
      finally
        F.Free;
      end;

  EnsureService probes the endpoint, attaches to a running service or starts
  trafilatura_lf_service.py from the repository root (config/service.json).
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Trafilatura.Types, Trafilatura.Json, Trafilatura.Protocol, Trafilatura.Client,
  Trafilatura.Service.Manager;

type
  TTrafilaturaFacade = class(TCore_Object)
  private
    FBaseDir: string;
    FEndpoint: string;
    FAutoStart: Boolean;
    FClient: TTrafilaturaClient;
    FManager: TTrafilaturaServiceManager;
    FLastMessage: TPascalString;
    FServiceEnsured: Boolean;
    function GetLastMessage: TPascalString;
  public
    constructor Create(const BaseDir: string = ''; const Endpoint: string = TRAFILATURA_DEFAULT_ENDPOINT;
      AutoStart: Boolean = True);
    destructor Destroy; override;

    function EnsureService: Boolean;
    function ServiceAlive: Boolean;
    function Info: TTrafilaturaServiceInfo;
    function Health: TTrafilaturaHealth;
    function Extract(const ParamsJson: TPascalString): TTrafilaturaItemsResult;
    function ExtractUrl(const Url: string): TTrafilaturaItemsResult; overload;
    function ExtractUrl(const Url: string; const ExtraParamsJson: TPascalString): TTrafilaturaItemsResult; overload;
    function Metadata(const ParamsJson: TPascalString): TTrafilaturaItemsResult;
    function MetadataUrl(const Url: string): TTrafilaturaItemsResult; overload;
    function MetadataUrl(const Url: string; const ExtraParamsJson: TPascalString): TTrafilaturaItemsResult; overload;
    function Links(const ParamsJson: TPascalString): TTrafilaturaLinksResult;
    function LinksUrl(const Url: string): TTrafilaturaLinksResult; overload;
    function LinksUrl(const Url: string; const ExtraParamsJson: TPascalString): TTrafilaturaLinksResult; overload;
    function Feeds(const ParamsJson: TPascalString): TTrafilaturaFeedsResult;
    function FeedsUrl(const Url: string): TTrafilaturaFeedsResult; overload;
    function FeedsUrl(const Url: string; const ExtraParamsJson: TPascalString): TTrafilaturaFeedsResult; overload;
    function Html2Txt(const Html: string): TTrafilaturaTextResult; overload;
    function Html2Txt(const Html: string; const ExtraParamsJson: TPascalString): TTrafilaturaTextResult; overload;
    function Html2TxtParams(const ParamsJson: TPascalString): TTrafilaturaTextResult;
    function StopService: Boolean;

    property Endpoint: string read FEndpoint;
    property Client: TTrafilaturaClient read FClient;
    property Manager: TTrafilaturaServiceManager read FManager;
    property LastMessage: TPascalString read GetLastMessage;
  end;

implementation

constructor TTrafilaturaFacade.Create(const BaseDir, Endpoint: string; AutoStart: Boolean);
begin
  inherited Create;
  if BaseDir <> '' then
    FBaseDir := BaseDir
  else
    FBaseDir := TrafilaturaExeDir;
  FEndpoint := Endpoint;
  FAutoStart := AutoStart;
  FLastMessage := '';
  FServiceEnsured := False;
  FClient := TTrafilaturaClient.Create(FEndpoint, TRAFILATURA_SERVICE_APP_NAME);
  FManager := nil;
end;

destructor TTrafilaturaFacade.Destroy;
begin
  if FClient <> nil then
    DisposeObject(FClient);
  if FManager <> nil then
    DisposeObject(FManager);
  inherited Destroy;
end;

function TTrafilaturaFacade.GetLastMessage: TPascalString;
begin
  if FLastMessage <> '' then
    Result := FLastMessage
  else if FClient <> nil then
    Result := FClient.LastError
  else
    Result := '';
end;

function TTrafilaturaFacade.ServiceAlive: Boolean;
begin
  Result := (FClient <> nil) and FClient.ServicePresent(8000);
end;

function TTrafilaturaFacade.EnsureService: Boolean;
var
  cfg: TTrafilaturaServiceConfig;
  msg: TPascalString;
begin
  if FServiceEnsured then
    Exit(True);
  if ServiceAlive then
    begin
      FServiceEnsured := True;
      FLastMessage := 'zTrafilatura-LF service already running at ' + FEndpoint;
      Exit(True);
    end;
  if not FAutoStart then
    begin
      FLastMessage := 'zTrafilatura-LF service is not answering at ' + FEndpoint + ' (auto-start disabled)';
      Exit(False);
    end;
  cfg := TrafilaturaDefaultServiceConfig(FBaseDir, FEndpoint, '');
  FManager := TTrafilaturaServiceManager.Create(cfg);
  if not FManager.EnsureRunning(msg) then
    begin
      FLastMessage := msg;
      Exit(False);
    end;
  FLastMessage := msg;
  FServiceEnsured := True;
  Result := True;
end;

function TTrafilaturaFacade.Info: TTrafilaturaServiceInfo;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Info(TRAFILATURA_TIMEOUT_INFO_MS);
end;

function TTrafilaturaFacade.Health: TTrafilaturaHealth;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Health(TRAFILATURA_TIMEOUT_INFO_MS);
end;

function TTrafilaturaFacade.Extract(const ParamsJson: TPascalString): TTrafilaturaItemsResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Extract(ParamsJson, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaFacade.ExtractUrl(const Url: string): TTrafilaturaItemsResult;
var
  e: TPascalString;
begin
  e := '';
  Result := ExtractUrl(Url, e);
end;

function TTrafilaturaFacade.ExtractUrl(const Url: string; const ExtraParamsJson: TPascalString): TTrafilaturaItemsResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.ExtractUrl(Url, ExtraParamsJson, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaFacade.Metadata(const ParamsJson: TPascalString): TTrafilaturaItemsResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Metadata(ParamsJson, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaFacade.MetadataUrl(const Url: string): TTrafilaturaItemsResult;
var
  e: TPascalString;
begin
  e := '';
  Result := MetadataUrl(Url, e);
end;

function TTrafilaturaFacade.MetadataUrl(const Url: string; const ExtraParamsJson: TPascalString): TTrafilaturaItemsResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.MetadataUrl(Url, ExtraParamsJson, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaFacade.Links(const ParamsJson: TPascalString): TTrafilaturaLinksResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Links(ParamsJson, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaFacade.LinksUrl(const Url: string): TTrafilaturaLinksResult;
var
  e: TPascalString;
begin
  e := '';
  Result := LinksUrl(Url, e);
end;

function TTrafilaturaFacade.LinksUrl(const Url: string; const ExtraParamsJson: TPascalString): TTrafilaturaLinksResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.LinksUrl(Url, ExtraParamsJson, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaFacade.Feeds(const ParamsJson: TPascalString): TTrafilaturaFeedsResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Feeds(ParamsJson, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaFacade.FeedsUrl(const Url: string): TTrafilaturaFeedsResult;
var
  e: TPascalString;
begin
  e := '';
  Result := FeedsUrl(Url, e);
end;

function TTrafilaturaFacade.FeedsUrl(const Url: string; const ExtraParamsJson: TPascalString): TTrafilaturaFeedsResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.FeedsUrl(Url, ExtraParamsJson, TRAFILATURA_TIMEOUT_EXTRACT_MS);
end;

function TTrafilaturaFacade.Html2Txt(const Html: string): TTrafilaturaTextResult;
var
  e: TPascalString;
begin
  e := '';
  Result := Html2Txt(Html, e);
end;

function TTrafilaturaFacade.Html2Txt(const Html: string; const ExtraParamsJson: TPascalString): TTrafilaturaTextResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Html2Txt(Html, ExtraParamsJson, TRAFILATURA_TIMEOUT_FETCH_MS);
end;

function TTrafilaturaFacade.Html2TxtParams(const ParamsJson: TPascalString): TTrafilaturaTextResult;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False;
      Result.ErrorCode := 'SERVICE_NOT_READY';
      Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Html2TxtParams(ParamsJson, TRAFILATURA_TIMEOUT_FETCH_MS);
end;

function TTrafilaturaFacade.StopService: Boolean;
begin
  Result := False;
  if FManager <> nil then
    Result := FManager.StopService(15000)
  else if FClient <> nil then
    Result := FClient.Shutdown;
end;

end.
