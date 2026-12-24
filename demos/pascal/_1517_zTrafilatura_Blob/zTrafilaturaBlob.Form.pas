unit zTrafilaturaBlob.Form;
{ zTrafilaturaBlob.Form - zero-copy blob viewer demo. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Trafilatura.Types, Trafilatura.Facade, Trafilatura.Blob, TrafilaturaDemo.Kit;

type
  TfrmTrafilaturaBlob = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl: TLabel;
    edtUrl: TEdit;
    btnRun: TButton;
    lblStatus: TLabel;
    lblHint: TLabel;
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
  frmTrafilaturaBlob: TfrmTrafilaturaBlob;

implementation

{$R *.lfm}

procedure TfrmTrafilaturaBlob.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmTrafilaturaBlob.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmTrafilaturaBlob.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FOutPath := CmdValue('out', CapSideFile('_mapped.md'));
  FLog := TStringList.Create;
  edtUrl.Text := CmdValue('url', 'https://www.gutenberg.org/about/');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TTrafilaturaFacade.Create(FBase, TRAFILATURA_DEFAULT_ENDPOINT, True);
  AppendLog('Zero-Copy Viewer 启动；演示 save_blob + CreateFileMapping 映射读取');
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备验证零拷贝 Blob…'); end
  else SetStatus('就绪：输入网址后点击验证');
end;

procedure TfrmTrafilaturaBlob.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmTrafilaturaBlob.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False; RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence; Close;
end;

procedure TfrmTrafilaturaBlob.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmTrafilaturaBlob.RunWork: Boolean;
var
  url: string;
  info: TTrafilaturaServiceInfo;
  r: TTrafilaturaItemsResult;
  v: TTrafilaturaBlobView;
  ok, mapped: Boolean;
  head: string;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    url := Trim(edtUrl.Text); FLastOk := False; FLastSummary := '';
    AppendLog('--- 开始：extract(save_blob=true, blob_format=text) url=' + url);
    SetStatus('连接 zTrafilatura-LF 服务…');
    if not FFacade.EnsureService then begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info; AppendLog('服务：' + info.Summary);
    SetStatus('服务端写入 spool 文件并返回 Blob 引用…');
    r := FFacade.ExtractUrl(url, TPascalString('{"output_format":"markdown","with_metadata":true,"save_blob":true,"blob_format":"text"}'));
    ok := r.Ok and r.Blob.Present;
    FLastSummary := r.Summary.Text; mapped := False;
    if ok then
    begin
      AppendLog('Blob：' + r.Blob.Summary + ' name=' + r.Blob.Name + ' mime=' + r.Blob.Mime);
      AppendLog('spool path：' + r.Blob.Path);
      v := TTrafilaturaBlobView.Create;
      try
        mapped := v.OpenRef(r.Blob);
        if mapped then
        begin
          AppendLog(Format('零拷贝映射：mapped=%s size=%d ptr=0x%p is_mapped=%s',
            [BoolToStr(mapped, True), v.Size, Pointer(v.Data), BoolToStr(v.IsMapped, True)]));
          if (v.Data <> nil) and (v.Size > 0) then
            begin
              head := string(AnsiString(Copy(PAnsiChar(v.Data), 1, 120)));
              AppendLog('映射首 120 字节：' + StringReplace(StringReplace(head, #13#10, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
              CapWriteText(FOutPath, v.AsString);
              AppendLog('映射内容已另存：' + FOutPath);
              FLastSummary := FLastSummary + Format(' | mmap=%d bytes', [v.Size]);
            end
          else ok := False;
        end
        else AppendLog('映射失败：' + v.Path);
      finally
        v.Free;
      end;
    end
    else AppendLog('提取失败：' + r.ErrorCode + ': ' + r.ErrorMessage);
    ok := ok and mapped;
    FLastOk := ok;
    if ok then begin SetStatus('完成：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmTrafilaturaBlob.SaveEvidence;
var detail, json: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"mapped_file":' + JsonQuote(FOutPath) + ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.