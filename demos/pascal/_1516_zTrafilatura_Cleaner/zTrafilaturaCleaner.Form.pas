unit zTrafilaturaCleaner.Form;
{ zTrafilaturaCleaner.Form - offline HTML to plain text demo (trafilatura.html2txt). }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Trafilatura.Types, Trafilatura.Facade, TrafilaturaDemo.Kit;

type
  TfrmTrafilaturaCleaner = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblHint: TLabel;
    lblHtml: TLabel;
    memHtml: TMemo;
    btnRun: TButton;
    lblStatus: TLabel;
    lblText: TLabel;
    memText: TMemo;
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
  frmTrafilaturaCleaner: TfrmTrafilaturaCleaner;

implementation

{$R *.lfm}

const
  DEFAULT_HTML =
    '<html><head><title>Offline Article</title></head><body>' +
    '<nav>导航菜单 首页 产品 关于</nav><article><h1>Offline HTML Cleaner</h1>' +
    '<p>Trafilatura html2txt converts local HTML into clean plain text without any network access.</p>' +
    '<p>This demo sends the raw HTML through LingoFuse to the Pascal client and renders the result.</p>' +
    '</article><footer>版权信息 2026</footer></body></html>';

procedure TfrmTrafilaturaCleaner.AppendLog(const S: string);
begin
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmTrafilaturaCleaner.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmTrafilaturaCleaner.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FOutPath := CmdValue('out', CapSideFile('_clean.txt'));
  FLog := TStringList.Create;
  memHtml.Lines.Text := StringReplace(DEFAULT_HTML, '</p><p>', '</p>'#13#10'<p>', [rfReplaceAll]);
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TTrafilaturaFacade.Create(FBase, TRAFILATURA_DEFAULT_ENDPOINT, True);
  AppendLog('Offline HTML Cleaner 启动；无需联网，只有 LingoFuse 本地 IPC');
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备清洗 HTML…'); end
  else SetStatus('就绪：粘贴 HTML 后点击清洗');
end;

procedure TfrmTrafilaturaCleaner.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmTrafilaturaCleaner.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False; RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence; Close;
end;

procedure TfrmTrafilaturaCleaner.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmTrafilaturaCleaner.RunWork: Boolean;
var
  info: TTrafilaturaServiceInfo;
  r: TTrafilaturaTextResult;
  ok: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    FLastOk := False; FLastSummary := '';
    AppendLog(Format('--- 开始离线清洗：HTML %d 字节', [Length(memHtml.Text)]));
    SetStatus('连接 zTrafilatura-LF 服务…');
    if not FFacade.EnsureService then begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info; AppendLog('服务：' + info.Summary);
    SetStatus('离线转换 HTML → 纯文本…');
    r := FFacade.Html2Txt(memHtml.Text);
    ok := r.Ok and (r.TextChars > 0);
    FLastSummary := r.Summary.Text;
    if ok then
    begin
      memText.Lines.Text := r.Text.Text;
      CapWriteText(FOutPath, r.Text.Text);
      AppendLog('html2txt：' + r.Summary);
      AppendLog('清洗结果：' + r.Text.Text);
      AppendLog('结果已写入：' + FOutPath);
    end
    else AppendLog('html2txt 失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    FLastOk := ok;
    if ok then begin SetStatus('完成：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmTrafilaturaCleaner.SaveEvidence;
var detail, json: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"clean_file":' + JsonQuote(FOutPath) + ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.