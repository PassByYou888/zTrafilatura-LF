unit zTrafilaturaMeta.Form;
{ zTrafilaturaMeta.Form - metadata inspector demo (trafilatura.metadata). }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Trafilatura.Types, Trafilatura.Facade, TrafilaturaDemo.Kit;

type
  TfrmTrafilaturaMeta = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl: TLabel;
    edtUrl: TEdit;
    btnRun: TButton;
    lblStatus: TLabel;
    memMeta: TMemo;
    lblHint: TLabel;
    tmrAuto: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnRunClick(Sender: TObject);
    procedure tmrAutoTimer(Sender: TObject);
  private
    FFacade: TTrafilaturaFacade;
    FAuto, FRunning, FLastOk: Boolean;
    FBase, FJsonPath, FLogPath, FShotPath, FOutPath: string;
    FLog: TStringList; FLastSummary: string;
    procedure AppendLog(const S: string);
    procedure SetStatus(const S: string);
    function RunWork: Boolean;
    procedure SaveEvidence;
  end;

var
  frmTrafilaturaMeta: TfrmTrafilaturaMeta;

implementation

{$R *.lfm}

procedure TfrmTrafilaturaMeta.AppendLog(const S: string);
begin
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmTrafilaturaMeta.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmTrafilaturaMeta.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FOutPath := CmdValue('out', CapSideFile('_meta.json'));
  FLog := TStringList.Create;
  edtUrl.Text := CmdValue('url', 'https://www.gutenberg.org/about/');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TTrafilaturaFacade.Create(FBase, TRAFILATURA_DEFAULT_ENDPOINT, True);
  AppendLog('Metadata Inspector 启动；端点 ipc:trafilatura');
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备读取元数据…'); end
  else SetStatus('就绪：输入网址后点击检查');
end;

procedure TfrmTrafilaturaMeta.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmTrafilaturaMeta.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False; RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence; Close;
end;

procedure TfrmTrafilaturaMeta.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmTrafilaturaMeta.RunWork: Boolean;
var url: string; info: TTrafilaturaServiceInfo; r: TTrafilaturaItemsResult; ok: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    url := Trim(edtUrl.Text); FLastOk := False; FLastSummary := '';
    AppendLog('--- 开始读取元数据：' + url);
    SetStatus('连接 zTrafilatura-LF 服务…');
    if not FFacade.EnsureService then begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info; AppendLog('服务：' + info.Summary);
    SetStatus('解析标题、作者、日期、站点与描述…');
    r := FFacade.MetadataUrl(url, TPascalString('{"with_metadata":true}'));
    ok := r.Ok and (r.ItemsCount > 0);
    FLastSummary := r.Summary.Text;
    if ok then
    begin
      memMeta.Lines.Text := StringReplace(r.ItemsJson.Text, '},{', '},'#13#10'{', [rfReplaceAll]);
      CapWriteText(FOutPath, r.ItemsJson.Text);
      AppendLog('metadata：' + r.Summary);
      AppendLog('字段已写入：' + FOutPath);
      FLastSummary := FLastSummary + ' | meta_file=' + ExtractFileName(FOutPath);
    end
    else AppendLog('metadata 失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    FLastOk := ok;
    if ok then begin SetStatus('完成：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmTrafilaturaMeta.SaveEvidence;
var detail, json: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"meta_file":' + JsonQuote(FOutPath) + ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.