program zTrafilatura_CLI;
{ ============================================================================
  _1510_zTrafilatura_CLI - console workbench for zTrafilatura-LF.

  Modes:
    all (default)  info + health + extract + metadata + links + feeds +
                   html2txt + zero-copy blob + batch extract
    extract | metadata | links | feeds | html2txt | blob | batch
  Options: --url=<url> --mode=<name> --endpoint=ipc:trafilatura
           --base=<repo dir> --json=<out.json> --log=<run.log> --no-start
  ============================================================================ }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

uses
  SysUtils, StrUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Trafilatura.Types, Trafilatura.Client, Trafilatura.Blob, Trafilatura.Facade;

const
  SAMPLE_HTML = '<html><body><article><h1>Offline Cleaner</h1>' +
    '<p>Trafilatura html2txt converts local HTML into clean text without network.</p>' +
    '<p>LingoFuse carries every request and response as UTF-8 JSON.</p>' +
    '</article></body></html>';

var
  GMode, GUrl, GEndpoint, GBaseDir, GJsonOut, GLogPath: string;
  GAutoStart: Boolean;
  GLog: TStringList;
  GPass, GTotal: Integer;

procedure LogLine(const S: string);
begin
  if GLog <> nil then
    GLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
  WriteLn(S);
end;

function HasFlag(const Name: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 1 to ParamCount do
    if SameText(ParamStr(i), '--' + Name) then
      Exit(True);
end;

function FindOpt(const Name, Def: string): string;
var
  i: Integer;
  prefix, a: string;
begin
  Result := Def;
  prefix := '--' + LowerCase(Name) + '=';
  for i := 1 to ParamCount do
    begin
      a := ParamStr(i);
      if Copy(LowerCase(a), 1, Length(prefix)) = prefix then
        Exit(Copy(a, Length(prefix) + 1, MaxInt));
    end;
end;

function JQ(const S: string): string;
begin
  Result := '"' + StringReplace(StringReplace(StringReplace(S, '\', '\\', [rfReplaceAll]),
    '"', '\"', [rfReplaceAll]), #13#10, '\n', [rfReplaceAll]) + '"';
end;

procedure SaveText(const Path, Content: string);
var
  fs: TFileStream;
  b: TBytes;
begin
  if Path = '' then
    Exit;
  fs := TFileStream.Create(Path, fmCreate);
  try
    b := TEncoding.UTF8.GetBytes(Content);
    if Length(b) > 0 then
      fs.WriteBuffer(b[0], Length(b));
  finally
    fs.Free;
  end;
end;

procedure Count(const Name: string; OK: Boolean; const Detail: string);
begin
  Inc(GTotal);
  if OK then
    Inc(GPass);
  LogLine(Format('[%s] %s %s', [BoolToStr(OK, True), Name, Detail]));
end;

function DoExtract(F: TTrafilaturaFacade; const Url: string): Boolean;
var
  R: TTrafilaturaItemsResult;
begin
  R := F.ExtractUrl(Url, '{"output_format":"markdown","with_metadata":true}');
  Result := R.Ok and (R.ItemsCount > 0) and (R.OkCount > 0);
  Count('extract', Result, R.Summary.Text);
  if Result then
    LogLine('  preview: ' + Copy(StringReplace(R.ItemsJson.Text, #10, ' ', [rfReplaceAll]), 1, 240))
  else
    LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
  if (GMode = 'extract') and (GJsonOut <> '') then
    SaveText(GJsonOut, '{"ok":' + BoolToStr(Result, True) + ',"mode":"extract","summary":' +
      JQ(R.Summary.Text) + ',"raw":' + Copy(R.RawJSON.Text, 1, MaxInt) + '}');
end;

function DoMetadata(F: TTrafilaturaFacade; const Url: string): Boolean;
var
  R: TTrafilaturaItemsResult;
begin
  R := F.MetadataUrl(Url);
  Result := R.Ok and (R.ItemsCount > 0);
  Count('metadata', Result, R.Summary.Text);
  if Result then
    LogLine('  meta: ' + Copy(R.ItemsJson.Text, 1, 320))
  else
    LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
  if (GMode = 'metadata') and (GJsonOut <> '') then
    SaveText(GJsonOut, '{"ok":' + BoolToStr(Result, True) + ',"mode":"metadata","summary":' +
      JQ(R.Summary.Text) + ',"raw":' + Copy(R.RawJSON.Text, 1, MaxInt) + '}');
end;

function DoLinks(F: TTrafilaturaFacade; const Url: string): Boolean;
var
  R: TTrafilaturaLinksResult;
begin
  R := F.LinksUrl(Url);
  Result := R.Ok and (R.LinksCount > 0);
  Count('links', Result, R.Summary.Text);
  if Result then
    LogLine('  links: ' + Copy(R.LinksJson.Text, 1, 260))
  else
    LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
  if (GMode = 'links') and (GJsonOut <> '') then
    SaveText(GJsonOut, '{"ok":' + BoolToStr(Result, True) + ',"mode":"links","summary":' +
      JQ(R.Summary.Text) + ',"raw":' + Copy(R.RawJSON.Text, 1, MaxInt) + '}');
end;

function DoFeeds(F: TTrafilaturaFacade; const Url: string): Boolean;
var
  R: TTrafilaturaFeedsResult;
begin
  R := F.FeedsUrl(Url);
  Result := R.Ok;
  Count('feeds', Result, R.Summary.Text);
  if not Result then
    LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
end;

function DoHtml2Txt(F: TTrafilaturaFacade): Boolean;
var
  R: TTrafilaturaTextResult;
begin
  R := F.Html2Txt(SAMPLE_HTML, '');
  Result := R.Ok and (R.TextChars > 0);
  Count('html2txt', Result, R.Summary.Text + ' | ' + R.Text.Text);
  if (GMode = 'html2txt') and (GJsonOut <> '') then
    SaveText(GJsonOut, '{"ok":' + BoolToStr(Result, True) + ',"mode":"html2txt","text":' +
      JQ(R.Text.Text) + ',"raw":' + Copy(R.RawJSON.Text, 1, MaxInt) + '}');
end;

function DoBlob(F: TTrafilaturaFacade; const Url: string): Boolean;
var
  R: TTrafilaturaItemsResult;
  V: TTrafilaturaBlobView;
  head: string;
  mapped, ok: Boolean;
  detail: string;
begin
  R := F.ExtractUrl(Url, '{"output_format":"markdown","save_blob":true,"blob_format":"text","with_metadata":true}');
  ok := R.Ok and R.Blob.Present;
  mapped := False;
  detail := R.Summary.Text;
  head := '';
  if ok then
    begin
      V := TTrafilaturaBlobView.Create;
      try
        mapped := V.OpenRef(R.Blob);
        if mapped then
          begin
            detail := detail + Format(' | zero-copy mapped=%s size=%d ptr=0x%p',
              [BoolToStr(V.IsMapped, True), V.Size, Pointer(V.Data)]);
            if (V.Data <> nil) and (V.Size > 0) then
              begin
                head := string(AnsiString(Copy(PAnsiChar(V.Data), 1, 96)));
                detail := detail + ' | head=' + StringReplace(head, #10, ' ', [rfReplaceAll]);
              end;
          end;
        ok := ok and mapped and (V.Size > 0);
      finally
        V.Free;
      end;
    end;
  Count('blob', ok, detail);
  if (GMode = 'blob') and (GJsonOut <> '') then
    SaveText(GJsonOut, '{"ok":' + BoolToStr(ok, True) + ',"mode":"blob","mapped":' +
      BoolToStr(mapped, True) + ',"summary":' + JQ(detail) + '}');
  Result := ok;
end;

function DoBatch(F: TTrafilaturaFacade): Boolean;
var
  R: TTrafilaturaItemsResult;
  params: string;
begin
  params := '{"urls":["https://www.gutenberg.org/about/","https://quotes.toscrape.com/"],' +
    '"output_format":"txt","max_items":4}';
  R := F.Extract(TPascalString(params));
  Result := R.Ok and (R.ItemsCount >= 2) and (R.OkCount >= 2);
  Count('batch', Result, R.Summary.Text);
  if Result then
    LogLine('  batch preview: ' + Copy(StringReplace(R.ItemsJson.Text, #10, ' ', [rfReplaceAll]), 1, 260))
  else
    LogLine('  error: ' + R.ErrorCode + ': ' + R.ErrorMessage);
  if (GMode = 'batch') and (GJsonOut <> '') then
    SaveText(GJsonOut, '{"ok":' + BoolToStr(Result, True) + ',"mode":"batch","summary":' +
      JQ(R.Summary.Text) + ',"raw":' + Copy(R.RawJSON.Text, 1, MaxInt) + '}');
end;

var
  F: TTrafilaturaFacade;
  info: TTrafilaturaServiceInfo;
  h: TTrafilaturaHealth;
  ok: Boolean;
  allOk: Boolean;
  resultJson: string;
begin
  GMode := LowerCase(FindOpt('mode', 'all'));
  GEndpoint := FindOpt('endpoint', TRAFILATURA_DEFAULT_ENDPOINT);
  GBaseDir := FindOpt('base', '');
  GUrl := FindOpt('url', '');
  GJsonOut := FindOpt('json', '');
  GLogPath := FindOpt('log', '');
  GAutoStart := not HasFlag('no-start');
  GLog := TStringList.Create;
  GPass := 0;
  GTotal := 0;
  allOk := False;
  try
    LogLine(Format('zTrafilatura-LF CLI start mode=%s endpoint=%s', [GMode, GEndpoint]));
    F := TTrafilaturaFacade.Create(GBaseDir, GEndpoint, GAutoStart);
    try
      if not F.EnsureService then
        begin
          LogLine('SERVICE_NOT_READY: ' + F.LastMessage.Text);
          ExitCode := 3;
          exit;
        end;
      if GMode = 'all' then
        begin
          info := F.Info;
          Count('info', info.Ok, info.Summary.Text);
          h := F.Health;
          Count('health', h.Ok, h.Summary.Text);
          DoExtract(F, 'https://www.gutenberg.org/about/');
          DoMetadata(F, 'https://www.gutenberg.org/about/');
          DoLinks(F, 'https://quotes.toscrape.com/');
          DoFeeds(F, 'https://quotes.toscrape.com/');
          DoHtml2Txt(F);
          DoBlob(F, 'https://www.gutenberg.org/about/');
          DoBatch(F);
          allOk := (GPass = GTotal);
          LogLine(Format('SUMMARY passed=%d/%d', [GPass, GTotal]));
          if GJsonOut <> '' then
            begin
              resultJson := '{"ok":' + BoolToStr(allOk, True) + ',"mode":"all","passed":' +
                IntToStr(GPass) + ',"total":' + IntToStr(GTotal) + ',"ts":' +
                JQ(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
              SaveText(GJsonOut, resultJson);
            end;
          if allOk then
            LogLine('DEMO_OK')
          else
            LogLine('DEMO_FAILED');
        end
      else if GMode = 'extract' then
        allOk := DoExtract(F, IfThen(GUrl = '', 'https://www.gutenberg.org/about/', GUrl))
      else if GMode = 'metadata' then
        allOk := DoMetadata(F, IfThen(GUrl = '', 'https://www.gutenberg.org/about/', GUrl))
      else if GMode = 'links' then
        allOk := DoLinks(F, IfThen(GUrl = '', 'https://quotes.toscrape.com/', GUrl))
      else if GMode = 'feeds' then
        allOk := DoFeeds(F, IfThen(GUrl = '', 'https://quotes.toscrape.com/', GUrl))
      else if GMode = 'html2txt' then
        allOk := DoHtml2Txt(F)
      else if GMode = 'blob' then
        allOk := DoBlob(F, IfThen(GUrl = '', 'https://www.gutenberg.org/about/', GUrl))
      else if GMode = 'batch' then
        allOk := DoBatch(F)
      else
        begin
          LogLine('unknown mode: ' + GMode);
          ExitCode := 2;
          exit;
        end;
      if GMode <> 'all' then
        begin
          if allOk then
            LogLine('DEMO_OK')
          else
            LogLine('DEMO_FAILED');
          if GJsonOut <> '' then
            SaveText(GJsonOut, '{"ok":' + BoolToStr(allOk, True) + ',"mode":' + JQ(GMode) +
              ',"ts":' + JQ(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}');
        end;
      if not allOk then
        ExitCode := 1;
    finally
      F.Free;
    end;
  finally
    if GLogPath <> '' then
      try
        GLog.SaveToFile(GLogPath);
      except
      end;
    if GLog <> nil then
      GLog.Free;
  end;
end.
