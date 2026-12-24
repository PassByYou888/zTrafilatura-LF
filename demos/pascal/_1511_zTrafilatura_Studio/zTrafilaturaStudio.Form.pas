unit zTrafilaturaStudio.Form;
{ zTrafilaturaStudio.Form - multi-mode workbench for zTrafilatura-LF.
  Layout lives in zTrafilaturaStudio.Form.lfm; this unit only wires behaviour. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Trafilatura.Types, Trafilatura.Facade, Trafilatura.Blob, TrafilaturaDemo.Kit;

type
  TfrmTrafilaturaStudio = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl: TLabel;
    edtUrl: TEdit;
    lblMode: TLabel;
    cboMode: TComboBox;
    lblFormat: TLabel;
    cboFormat: TComboBox;
    chkBlob: TCheckBox;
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
    FBase, FJsonPath, FLogPath, FShotPath: string;
    FLog: TStringList;
    FLastSummary: string;
    procedure AppendLog(const S: string);
    procedure SetStatus(const S: string);
    function RunWork: Boolean;
    procedure SaveEvidence;
  end;

var
  frmTrafilaturaStudio: TfrmTrafilaturaStudio;

implementation

{$R *.lfm}

const
  SAMPLE_HTML = '<html><body><article><h1>Offline Cleaner</h1><p>Trafilatura html2txt turns local HTML into clean text.</p></article></body></html>';

procedure TfrmTrafilaturaStudio.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmTrafilaturaStudio.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmTrafilaturaStudio.FormCreate(Sender: TObject);
var m: string;
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtUrl.Text := CmdValue('url', 'https://www.gutenberg.org/about/');
  m := LowerCase(CmdValue('mode', 'extract'));
  if m = 'metadata' then cboMode.ItemIndex := 1
  else if m = 'links' then cboMode.ItemIndex := 2
  else if m = 'feeds' then cboMode.ItemIndex := 3
  else if m = 'html2txt' then cboMode.ItemIndex := 4
  else cboMode.ItemIndex := 0;
  m := LowerCase(CmdValue('format', 'markdown'));
  if m = 'txt' then cboFormat.ItemIndex := 0
  else if m = 'json' then cboFormat.ItemIndex := 2
  else cboFormat.ItemIndex := 1;
  chkBlob.Checked := CmdValue('blob', '0') = '1';
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TTrafilaturaFacade.Create(FBase, TRAFILATURA_DEFAULT_ENDPOINT, True);
  AppendLog('zTrafilatura-LF Studio 已启动；端点 ipc:trafilatura；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备运行…'); end
  else SetStatus('就绪：选择模式后开始');
end;

procedure TfrmTrafilaturaStudio.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmTrafilaturaStudio.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmTrafilaturaStudio.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmTrafilaturaStudio.RunWork: Boolean;
var
  url, extra, fmt: string;
  mode, i: Integer;
  info: TTrafilaturaServiceInfo;
  ir: TTrafilaturaItemsResult;
  lr: TTrafilaturaLinksResult;
  fr: TTrafilaturaFeedsResult;
  tr: TTrafilaturaTextResult;
  v: TTrafilaturaBlobView;
  ok: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    url := Trim(edtUrl.Text);
    mode := cboMode.ItemIndex;
    fmt := cboFormat.Items[cboFormat.ItemIndex];
    FLastOk := False; FLastSummary := '';
    AppendLog('--- 开始：mode=' + IntToStr(mode) + ' format=' + fmt + ' url=' + url);
    SetStatus('连接 zTrafilatura-LF 服务…');
    if not FFacade.EnsureService then
    begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info;
    AppendLog('服务：' + info.Summary);
    ok := False;
    if mode = 4 then
    begin
      SetStatus('离线清洗 HTML…');
      tr := FFacade.Html2Txt(SAMPLE_HTML);
      ok := tr.Ok and (tr.TextChars > 0);
      FLastSummary := tr.Summary.Text;
      if ok then begin AppendLog('html2txt：' + tr.Summary); AppendLog('文本：' + tr.Text.Text); end
      else AppendLog('html2txt 失败：' + tr.ErrorCode + ': ' + tr.ErrorMessage);
    end
    else if mode = 2 then
    begin
      SetStatus('扫描页面链接…');
      lr := FFacade.LinksUrl(url, TPascalString('{}'));
      ok := lr.Ok and (lr.LinksCount > 0);
      FLastSummary := lr.Summary.Text;
      if ok then begin AppendLog('links：' + lr.Summary); AppendLog('预览：' + Copy(lr.LinksJson.Text, 1, 520)); end
      else AppendLog('links 失败：' + lr.ErrorCode + ': ' + lr.ErrorMessage);
    end
    else if mode = 3 then
    begin
      SetStatus('发现 Feed 链接…');
      fr := FFacade.FeedsUrl(url, TPascalString('{}'));
      ok := fr.Ok;
      FLastSummary := fr.Summary.Text;
      if ok then begin AppendLog('feeds：' + fr.Summary); AppendLog('feeds json：' + Copy(fr.FeedsJson.Text, 1, 320)); end
      else AppendLog('feeds 失败：' + fr.ErrorCode + ': ' + fr.ErrorMessage);
    end
    else
    begin
      if mode = 0 then
      begin
        SetStatus('提取正文…');
        extra := '{"output_format":"' + fmt + '","with_metadata":true';
        if chkBlob.Checked then extra := extra + ',"save_blob":true,"blob_format":"text"';
        extra := extra + '}';
      end
      else
      begin
        SetStatus('读取元数据…');
        extra := '{"with_metadata":true}';
      end;
      if mode = 0 then
        ir := FFacade.ExtractUrl(url, TPascalString(extra))
      else
        ir := FFacade.MetadataUrl(url, TPascalString(extra));
      ok := ir.Ok and (ir.ItemsCount > 0);
      FLastSummary := ir.Summary.Text;
      if ok then
      begin
        AppendLog('结果：' + ir.Summary);
        AppendLog('JSON：' + Copy(ir.ItemsJson.Text, 1, 600));
        if ir.Blob.Present then
        begin
          v := TTrafilaturaBlobView.Create;
          try
            if v.OpenRef(ir.Blob) then
            begin
              AppendLog(Format('零拷贝映射：mapped=%s size=%d ptr=0x%p',
                [BoolToStr(v.IsMapped, True), v.Size, Pointer(v.Data)]));
              FLastSummary := FLastSummary + Format(' | mmap_size=%d', [v.Size]);
            end;
          finally
            v.Free;
          end;
        end;
      end
      else AppendLog('失败：' + ir.ErrorCode + ': ' + ir.ErrorMessage);
    end;
    FLastOk := ok;
    if ok then begin SetStatus('完成：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmTrafilaturaStudio.SaveEvidence;
var detail, json: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"mode":' + JsonQuote(cboMode.Text) +
    ',"format":' + JsonQuote(cboFormat.Text) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.