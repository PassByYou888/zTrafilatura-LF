unit zTrafilaturaReader.Form;
{ zTrafilaturaReader.Form - reader-style demo: URL -> markdown article via
  trafilatura.extract save_blob=true, displayed from a zero-copy blob view. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Trafilatura.Types, Trafilatura.Facade, Trafilatura.Blob, TrafilaturaDemo.Kit;

type
  TfrmTrafilaturaReader = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl: TLabel;
    edtUrl: TEdit;
    btnRun: TButton;
    lblStatus: TLabel;
    memArticle: TMemo;
    lblSource: TLabel;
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
  frmTrafilaturaReader: TfrmTrafilaturaReader;

implementation

{$R *.lfm}

procedure TfrmTrafilaturaReader.AppendLog(const S: string);
begin
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmTrafilaturaReader.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmTrafilaturaReader.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FOutPath := CmdValue('out', CapSideFile('_article.md'));
  FLog := TStringList.Create;
  edtUrl.Text := CmdValue('url', 'https://www.gutenberg.org/about/');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TTrafilaturaFacade.Create(FBase, TRAFILATURA_DEFAULT_ENDPOINT, True);
  AppendLog('Reader 启动；输出文件 ' + FOutPath);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备读取文章…'); end
  else SetStatus('就绪：输入网址后点击读取');
end;

procedure TfrmTrafilaturaReader.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmTrafilaturaReader.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False; RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence; Close;
end;

procedure TfrmTrafilaturaReader.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmTrafilaturaReader.RunWork: Boolean;
var
  url: string; info: TTrafilaturaServiceInfo; r: TTrafilaturaItemsResult;
  v: TTrafilaturaBlobView; ok: Boolean; art: string;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    url := Trim(edtUrl.Text); FLastOk := False; FLastSummary := '';
    AppendLog('--- 开始读取：' + url);
    SetStatus('连接 zTrafilatura-LF 服务…');
    if not FFacade.EnsureService then begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info; AppendLog('服务：' + info.Summary);
    SetStatus('提取正文并写入零拷贝 Blob…');
    r := FFacade.ExtractUrl(url, TPascalString('{"output_format":"markdown","with_metadata":true,"save_blob":true,"blob_format":"text"}'));
    ok := r.Ok and r.Blob.Present;
    FLastSummary := r.Summary.Text; art := '';
    if ok then
    begin
      v := TTrafilaturaBlobView.Create;
      try
        ok := v.OpenRef(r.Blob);
        if ok then
        begin
          art := v.AsString;
          AppendLog(Format('零拷贝读取：mapped=%s size=%d ptr=0x%p sha256=%s',
            [BoolToStr(v.IsMapped, True), v.Size, Pointer(v.Data), Copy(r.Blob.Sha256.Text, 1, 12)]));
          CapWriteText(FOutPath, art);
          AppendLog('文章已保存：' + FOutPath + Format('（%d 字符）', [Length(art)]));
          memArticle.Lines.Text := Copy(StringReplace(art, #13#10, #10, [rfReplaceAll]), 1, 6000);
          lblSource.Caption := '来源：' + url + '  |  ' + Format('%d 字符', [Length(art)]);
          FLastSummary := FLastSummary + Format(' | saved=%d chars', [Length(art)]);
        end
        else AppendLog('Blob 映射失败：' + r.Blob.Path.Text);
      finally
        v.Free;
      end;
    end
    else AppendLog('提取失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    FLastOk := ok and (Length(art) > 0);
    if FLastOk then begin SetStatus('完成：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := FLastOk;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmTrafilaturaReader.SaveEvidence;
var detail, json: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"article_file":' + JsonQuote(FOutPath) + ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.