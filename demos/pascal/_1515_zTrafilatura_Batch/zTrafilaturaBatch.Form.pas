unit zTrafilaturaBatch.Form;
{ zTrafilaturaBatch.Form - multi-URL batch extraction workbench. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Trafilatura.Types, Trafilatura.Facade, TrafilaturaDemo.Kit;

type
  TfrmTrafilaturaBatch = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrls: TLabel;
    memUrls: TMemo;
    lblFormat: TLabel;
    cboFormat: TComboBox;
    btnRun: TButton;
    lblStatus: TLabel;
    memLog: TMemo;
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
  frmTrafilaturaBatch: TfrmTrafilaturaBatch;

implementation

{$R *.lfm}

procedure TfrmTrafilaturaBatch.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmTrafilaturaBatch.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmTrafilaturaBatch.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FOutPath := CmdValue('out', CapSideFile('_batch.json'));
  FLog := TStringList.Create;
  memUrls.Lines.Text := 'https://www.gutenberg.org/about/' + #13#10 + 'https://quotes.toscrape.com/';
  cboFormat.ItemIndex := 1;
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TTrafilaturaFacade.Create(FBase, TRAFILATURA_DEFAULT_ENDPOINT, True);
  AppendLog('Batch Desk 启动；每行一个网址，一次提交给服务端批处理');
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备批处理…'); end
  else SetStatus('就绪：编辑网址列表后点击开始');
end;

procedure TfrmTrafilaturaBatch.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmTrafilaturaBatch.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False; RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence; Close;
end;

procedure TfrmTrafilaturaBatch.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmTrafilaturaBatch.RunWork: Boolean;
var
  i, n: Integer; arr, extra, line: string;
  info: TTrafilaturaServiceInfo;
  r: TTrafilaturaItemsResult;
  ok: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    arr := ''; n := 0;
    for i := 0 to memUrls.Lines.Count - 1 do
    begin
      line := Trim(memUrls.Lines[i]);
      if line = '' then Continue;
      if n > 0 then arr := arr + ',';
      arr := arr + '"' + StringReplace(StringReplace(line, '\', '\\', [rfReplaceAll]), '"', '\"', [rfReplaceAll]) + '"';
      Inc(n);
    end;
    FLastOk := False; FLastSummary := '';
    AppendLog(Format('--- 开始批处理：%d 个网址，格式 %s', [n, cboFormat.Items[cboFormat.ItemIndex]]));
    if n = 0 then begin AppendLog('网址列表为空'); FLastSummary := '网址列表为空'; Exit; end;
    SetStatus('连接 zTrafilatura-LF 服务…');
    if not FFacade.EnsureService then begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info; AppendLog('服务：' + info.Summary);
    SetStatus(Format('批量提取 %d 个网址…', [n]));
    extra := '{"urls":[' + arr + '],"output_format":"' + cboFormat.Items[cboFormat.ItemIndex] + '","max_items":8}';
    r := FFacade.Extract(TPascalString(extra));
    ok := r.Ok and (r.ItemsCount = n) and (r.OkCount = n);
    FLastSummary := r.Summary.Text;
    if r.Ok then
    begin
      AppendLog('批处理：' + r.Summary);
      AppendLog('预览：' + Copy(StringReplace(StringReplace(r.ItemsJson.Text, #13#10, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]), 1, 700));
      CapWriteText(FOutPath, r.ItemsJson.Text);
      AppendLog('结果已写入：' + FOutPath);
    end
    else AppendLog('批处理失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    FLastOk := ok;
    if ok then begin SetStatus('完成：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmTrafilaturaBatch.SaveEvidence;
var detail, json: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"batch_file":' + JsonQuote(FOutPath) + ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.