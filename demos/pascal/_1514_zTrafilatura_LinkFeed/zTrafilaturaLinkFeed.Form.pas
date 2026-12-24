unit zTrafilaturaLinkFeed.Form;
{ zTrafilaturaLinkFeed.Form - link scanner + feed discovery demo. }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Trafilatura.Types, Trafilatura.Facade, TrafilaturaDemo.Kit;

type
  TfrmTrafilaturaLinkFeed = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblUrl: TLabel;
    edtUrl: TEdit;
    lblFilter: TLabel;
    edtFilter: TEdit;
    btnRun: TButton;
    lblStatus: TLabel;
    lblLinks: TLabel;
    memLinks: TMemo;
    lblFeeds: TLabel;
    memFeeds: TMemo;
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
  frmTrafilaturaLinkFeed: TfrmTrafilaturaLinkFeed;

implementation

{$R *.lfm}

procedure TfrmTrafilaturaLinkFeed.AppendLog(const S: string);
begin
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmTrafilaturaLinkFeed.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmTrafilaturaLinkFeed.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FOutPath := CmdValue('out', CapSideFile('_links_feeds.txt'));
  FLog := TStringList.Create;
  edtUrl.Text := CmdValue('url', 'https://quotes.toscrape.com/');
  edtFilter.Text := CmdValue('filter', 'tag/');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TTrafilaturaFacade.Create(FBase, TRAFILATURA_DEFAULT_ENDPOINT, True);
  AppendLog('Link & Feed Finder 启动；端点 ipc:trafilatura');
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备扫描链接与 Feed…'); end
  else SetStatus('就绪：输入网址与过滤词后点击扫描');
end;

procedure TfrmTrafilaturaLinkFeed.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmTrafilaturaLinkFeed.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False; RunWork;
  Application.ProcessMessages; Sleep(400); Application.ProcessMessages;
  SaveEvidence; Close;
end;

procedure TfrmTrafilaturaLinkFeed.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

function TfrmTrafilaturaLinkFeed.RunWork: Boolean;
var
  url, flt, extra: string;
  info: TTrafilaturaServiceInfo;
  lr: TTrafilaturaLinksResult;
  fr: TTrafilaturaFeedsResult;
  ok: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    url := Trim(edtUrl.Text); flt := Trim(edtFilter.Text);
    FLastOk := False; FLastSummary := '';
    AppendLog('--- 开始扫描：' + url + ' filter=' + flt);
    SetStatus('连接 zTrafilatura-LF 服务…');
    if not FFacade.EnsureService then begin
      AppendLog('服务不可用：' + FFacade.LastMessage.Text);
      FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
    end;
    info := FFacade.Info; AppendLog('服务：' + info.Summary);
    if flt = '' then extra := '{}'
    else extra := '{"pattern":"' + StringReplace(StringReplace(flt, '\', '\\', [rfReplaceAll]), '"', '\"', [rfReplaceAll]) + '"}';
    SetStatus('扫描链接（过滤：' + flt + '）…');
    lr := FFacade.LinksUrl(url, TPascalString(extra));
    memLinks.Lines.Text := StringReplace(lr.LinksJson.Text, '},{', '},'#13#10'{', [rfReplaceAll]);
    AppendLog('links：' + lr.Summary);
    SetStatus('发现 Feed 链接…');
    fr := FFacade.FeedsUrl(url, TPascalString('{}'));
    memFeeds.Lines.Text := 'feeds=' + IntToStr(fr.FeedsCount) + ' pages=' + IntToStr(fr.PagesCrawled) +
      #13#10 + StringReplace(fr.FeedsJson.Text, '},{', '},'#13#10'{', [rfReplaceAll]);
    AppendLog('feeds：' + fr.Summary);
    ok := lr.Ok and fr.Ok and (lr.LinksCount > 0);
    FLastSummary := lr.Summary.Text + ' | ' + fr.Summary.Text;
    CapWriteText(FOutPath, 'LINKS'#13#10 + lr.LinksJson.Text + #13#10#13#10'FEEDS'#13#10 + fr.FeedsJson.Text);
    if ok then begin SetStatus('完成：' + FLastSummary); AppendLog('DEMO_OK'); end
    else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
    FLastOk := ok; Result := ok;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

procedure TfrmTrafilaturaLinkFeed.SaveEvidence;
var detail, json: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  json := '{"ok":' + BoolToStr(FLastOk, True) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"output_file":' + JsonQuote(FOutPath) + ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

end.