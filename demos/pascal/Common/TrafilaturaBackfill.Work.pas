unit TrafilaturaBackfill.Work;
{ Second-wave practical demos for zTrafilatura-LF (1581-1584). }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Math, Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json,
  Trafilatura.Types, Trafilatura.Json, Trafilatura.Facade;

function RunTrafilaturaScenario(const ScenarioId, Input1, Input2, OutDir: string;
  Facade: TTrafilaturaFacade; Log: TStrings; out Summary: string): Boolean;

implementation

function Jq(const S: string): string;
begin
  Result := StringReplace(StringReplace(StringReplace(S, '\', '\\', [rfReplaceAll]),
    '"', '\"', [rfReplaceAll]), #13#10, '\n', [rfReplaceAll]);
end;

function Csvq(const S: string): string;
begin
  Result := '"' + StringReplace(StringReplace(S, '"', '""', [rfReplaceAll]), #13#10, ' ', [rfReplaceAll]) + '"';
end;

procedure WriteUtf8Text(const Path, Content: string);
var fs: TFileStream; b: TBytes;
begin
  fs := TFileStream.Create(Path, fmCreate);
  try
    b := TEncoding.UTF8.GetBytes(Content);
    if Length(b) > 0 then fs.WriteBuffer(b[0], Length(b));
  finally fs.Free; end;
end;

function OutFile(const OutDir, Name: string): string;
begin
  Result := IncludeTrailingPathDelimiter(OutDir) + Name;
end;

function TrimOne(const S: string): string;
begin
  Result := Trim(StringReplace(StringReplace(S, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
end;

function ParseArrayText(const ArrText: string): TZ_JsonObject;
begin
  Result := TrafilaturaParseText(TPascalString('{"a":' + ArrText + '}'));
end;

function SplitPipes(const S: string): TStringList;
begin
  Result := TStringList.Create;
  Result.Delimiter := '|'; Result.StrictDelimiter := True;
  Result.DelimitedText := StringReplace(StringReplace(S, #13#10, '|', [rfReplaceAll]), #10, '|', [rfReplaceAll]);
end;

function UrlHost(const U: string): string;
var s: string; p: Integer;
begin
  Result := '';
  s := U;
  p := Pos('://', s);
  if p > 0 then Delete(s, 1, p + 2);
  p := Pos('/', s);
  if p > 0 then s := Copy(s, 1, p - 1);
  p := Pos(':', s);
  if p > 0 then s := Copy(s, 1, p - 1);
  Result := LowerCase(Trim(s));
end;

function RunDossier(const Url: string; Facade: TTrafilaturaFacade; Log: TStrings; const OutDir: string; out Summary: string): Boolean;
var
  mr, er: TTrafilaturaItemsResult;
  mroot: TZ_JsonObject; marr: TZ_JsonArray; mit: TZ_JsonObject;
  eroot: TZ_JsonObject; earr: TZ_JsonArray; eit: TZ_JsonObject;
  title, author, dt, site, desc, text, dossier, csv: string;
begin
  Log.Add('--- 文章档案袋：' + Url);
  mr := Facade.MetadataUrl(Url);
  Log.Add('metadata：' + mr.Summary);
  er := Facade.Extract(TPascalString('{"url":"' + Jq(Url) + '","output_format":"markdown","with_metadata":true,' +
    '"include_tables":true,"include_links":true,"favor_precision":true,"max_items":1}'));
  Log.Add('extract：' + er.Summary);
  Result := mr.Ok and er.Ok and (er.OkCount > 0);
  if not Result then begin Summary := '元数据或正文提取失败'; Exit; end;
  mroot := ParseArrayText(mr.ItemsJson.Text);
  eroot := ParseArrayText(er.ItemsJson.Text);
  try
    marr := mroot.A['a']; earr := eroot.A['a'];
    mit := nil; eit := nil;
    if (marr <> nil) and (marr.Count > 0) then mit := marr.O[0];
    if (earr <> nil) and (earr.Count > 0) then eit := earr.O[0];
    if mit <> nil then
      begin
        title := TrimOne(mit.S['title']);
        author := TrimOne(mit.S['author']);
        dt := TrimOne(mit.S['date']);
        site := TrimOne(mit.S['sitename']);
        desc := TrimOne(mit.S['description']);
      end;
    if eit <> nil then text := eit.S['text'] else text := '';
    dossier := '# 文章档案：' + title + #13#10#13#10 +
      '- URL: ' + Url + #13#10 +
      '- 网站: ' + site + #13#10 +
      '- 作者: ' + author + #13#10 +
      '- 日期: ' + dt + #13#10 +
      '- 摘要: ' + desc + #13#10 +
      '- 正文字符: ' + IntToStr(Length(text)) + #13#10#13#10 + '---'#13#10#13#10 + text;
    WriteUtf8Text(OutFile(OutDir, 'article_dossier.md'), dossier);
    csv := 'title,sitename,author,date,chars,file'#13#10 + Csvq(title) + ',' + Csvq(site) + ',' +
      Csvq(author) + ',' + Csvq(dt) + ',' + IntToStr(Length(text)) + ',' + Csvq('article_dossier.md') + #13#10;
    WriteUtf8Text(OutFile(OutDir, 'article_dossier.csv'), csv);
    Log.Add('标题：' + title);
    Log.Add('网站：' + site + ' | 作者：' + author + ' | 日期：' + dt);
    Log.Add('摘要：' + Copy(desc, 1, 90));
    Log.Add('正文预览：' + Copy(TrimOne(text), 1, 110));
    Log.Add('已导出 article_dossier.md / article_dossier.csv');
    Summary := Format('《%s》正文 %d 字符，已生成档案', [Copy(title, 1, 28), Length(text)]);
  finally
    if mroot <> nil then DisposeObject(mroot);
    if eroot <> nil then DisposeObject(eroot);
  end;
end;

function RunMarkdownVault(const UrlList: string; Facade: TTrafilaturaFacade; Log: TStrings; const OutDir: string; out Summary: string): Boolean;
var
  parts: TStringList; i: Integer; params, csv, u, text, fname, title: string;
  er: TTrafilaturaItemsResult; root: TZ_JsonObject; arr: TZ_JsonArray; it: TZ_JsonObject;
  n, totalChars: Integer;
begin
  parts := SplitPipes(UrlList);
  try
    params := '{"urls":[';
    for i := 0 to parts.Count - 1 do
      begin
        if Trim(parts[i]) = '' then Continue;
        if params[Length(params)] <> '[' then params := params + ',';
        params := params + '"' + Jq(Trim(parts[i])) + '"';
      end;
    params := params + '],"output_format":"markdown","with_metadata":true,"include_tables":true,"include_links":true,"max_items":20}';
    Log.Add(Format('--- Markdown 资料库归档：%d 个入口', [parts.Count]));
    er := Facade.Extract(TPascalString(params));
    Log.Add('extract：' + er.Summary);
    Result := er.Ok and (er.ItemsCount > 0);
    if not Result then begin Summary := er.Summary; Exit; end;
    root := ParseArrayText(er.ItemsJson.Text);
    try
      arr := root.A['a'];
      csv := 'seq,ok,chars,file,title,url'#13#10;
      n := 0; totalChars := 0;
      if arr <> nil then
        for i := 0 to arr.Count - 1 do
          begin
            it := arr.O[i];
            u := TrimOne(it.S['url']);
            text := it.S['text'];
            title := '';
            if Pos(#10'title:', text) > 0 then
              title := TrimOne(Copy(text, Pos(#10'title:', text) + 7, 70));
            if not it.B['ok'] then
              begin
                Log.Add(Format('%02d. [失败] %s : %s', [i + 1, u, TrimOne(it.S['error'])]));
                csv := csv + IntToStr(i + 1) + ',false,0,,,' + Csvq(u) + #13#10;
                Continue;
              end;
            Inc(n);
            totalChars := totalChars + Length(text);
            fname := Format('vault_%02d.md', [n]);
            WriteUtf8Text(OutFile(OutDir, fname), text);
            Log.Add(Format('%02d. %s ← %s (%d 字符)', [n, fname, Copy(u, 1, 52), Length(text)]));
            csv := csv + IntToStr(i + 1) + ',true,' + IntToStr(Length(text)) + ',' +
              Csvq(fname) + ',' + Csvq(Copy(title, 1, 80)) + ',' + Csvq(u) + #13#10;
          end;
      WriteUtf8Text(OutFile(OutDir, 'markdown_vault.csv'), csv);
      Log.Add('已导出 markdown_vault.csv');
      Result := n > 0;
      Summary := Format('归档 %d 篇 Markdown，总正文 %d 字符', [n, totalChars]);
    finally
      if root <> nil then DisposeObject(root);
    end;
  finally
    parts.Free;
  end;
end;

function RunLinkMatrix(const Url, Extra: string; Facade: TTrafilaturaFacade; Log: TStrings; const OutDir: string; out Summary: string): Boolean;
var
  maxLinks, i, nIn, nOut: Integer;
  rIn, rOut: TTrafilaturaLinksResult;
  root: TZ_JsonObject; arr: TZ_JsonArray; obj: TZ_JsonObject;
  csv, u, host: string;
  hosts, hcounts: TStringList;
  idx: Integer;

  procedure Collect(const Res: TTrafilaturaLinksResult; const Kind: string);
  var rr: TZ_JsonObject; aa: TZ_JsonArray; oo: TZ_JsonObject; k: Integer; uu, hh: string;
  begin
    if not Res.Ok then Exit;
    rr := ParseArrayText(Res.LinksJson.Text);
    try
      aa := rr.A['a'];
      if aa = nil then Exit;
      for k := 0 to aa.Count - 1 do
        begin
          oo := aa.O[k];
          if oo = nil then Continue;
          uu := TrimOne(oo.S['url']);
          if uu = '' then Continue;
          if Kind = 'internal' then Inc(nIn) else Inc(nOut);
          csv := csv + Kind + ',' + IntToStr(k + 1) + ',' + Csvq(uu) + ',' + Csvq(TrimOne(oo.S['text'])) + #13#10;
          hh := UrlHost(uu);
          if hh = '' then Continue;
          idx := hosts.IndexOf(hh);
          if idx < 0 then begin hosts.Add(hh); hcounts.Add('1'); end
          else hcounts[idx] := IntToStr(StrToInt(hcounts[idx]) + 1);
        end;
    finally
      if rr <> nil then DisposeObject(rr);
    end;
  end;

begin
  maxLinks := StrToIntDef(Trim(Extra), 120);
  if maxLinks < 10 then maxLinks := 10;
  if maxLinks > 500 then maxLinks := 500;
  Log.Add(Format('--- 内外链矩阵：%s（max_links=%d）', [Url, maxLinks]));
  rIn := Facade.LinksUrl(Url, TPascalString('{"same_domain":true,"max_links":' + IntToStr(maxLinks) + '}'));
  Log.Add('same_domain=true ：' + rIn.Summary);
  rOut := Facade.LinksUrl(Url, TPascalString('{"same_domain":false,"max_links":' + IntToStr(maxLinks) + '}'));
  Log.Add('same_domain=false：' + rOut.Summary);
  Result := rIn.Ok and rOut.Ok;
  if not Result then begin Summary := '链接接口失败'; Exit; end;
  hosts := TStringList.Create; hcounts := TStringList.Create;
  try
    csv := 'kind,seq,url,text'#13#10;
    nIn := 0; nOut := 0;
    Collect(rIn, 'internal');
    Collect(rOut, 'external');
    WriteUtf8Text(OutFile(OutDir, 'link_matrix.csv'), csv);
    csv := 'host,count'#13#10;
    for i := 0 to hosts.Count - 1 do
      csv := csv + Csvq(hosts[i]) + ',' + hcounts[i] + #13#10;
    WriteUtf8Text(OutFile(OutDir, 'link_domains.csv'), csv);
    Log.Add(Format('站内链接 %d 条，站外链接 %d 条，独立域名 %d 个', [nIn, nOut, hosts.Count]));
    for i := 0 to Min(8, hosts.Count - 1) do
      Log.Add(Format('  %-30s %s', [Copy(hosts[i], 1, 30), hcounts[i]]));
    Log.Add('已导出 link_matrix.csv / link_domains.csv');
    Result := (nIn + nOut) > 0;
    Summary := Format('站内 %d / 站外 %d / 独立域名 %d', [nIn, nOut, hosts.Count]);
  finally
    hosts.Free; hcounts.Free;
  end;
end;

function RunPrecisionBench(const UrlList: string; Facade: TTrafilaturaFacade; Log: TStrings; const OutDir: string; out Summary: string): Boolean;
const
  MODES: array[0..2] of string = ('default', 'precision', 'recall');
  FLAGS: array[0..2] of string = ('', ',"favor_precision":true', ',"favor_recall":true');
var
  parts: TStringList; u, mode, params, csv, text: string;
  i, m, chars: Integer; tot: array[0..2] of Int64;
  er: TTrafilaturaItemsResult; root: TZ_JsonObject; arr: TZ_JsonArray; it: TZ_JsonObject;
begin
  parts := SplitPipes(UrlList);
  try
    csv := 'url,mode,chars,wall_ms,ok'#13#10;
    Log.Add('--- 抽取精度基准（default / precision / recall）');
    for m := 0 to 2 do tot[m] := 0;
    Result := True;
    for i := 0 to parts.Count - 1 do
      begin
        u := Trim(parts[i]);
        if u = '' then Continue;
        Log.Add('URL：' + Copy(u, 1, 64));
        for m := 0 to 2 do
          begin
            mode := MODES[m];
            params := '{"url":"' + Jq(u) + '","output_format":"markdown","max_items":1' + FLAGS[m] + '}';
            er := Facade.Extract(TPascalString(params));
            chars := 0; text := '';
            if er.Ok and (er.OkCount > 0) then
              begin
                root := ParseArrayText(er.ItemsJson.Text);
                try
                  arr := root.A['a'];
                  if (arr <> nil) and (arr.Count > 0) then
                    begin
                      it := arr.O[0];
                      text := it.S['text'];
                      chars := Length(text);
                    end;
                finally
                  if root <> nil then DisposeObject(root);
                end;
              end
            else Result := False;
            Inc(tot[m], chars);
            csv := csv + Csvq(u) + ',' + mode + ',' + IntToStr(chars) + ',' +
              IntToStr(Round(er.WallMs)) + ',' + BoolToStr(er.Ok, True) + #13#10;
            Log.Add(Format('  %-9s %6d 字符  %5.0f ms', [mode, chars, er.WallMs]));
          end;
      end;
    WriteUtf8Text(OutFile(OutDir, 'precision_bench.csv'), csv);
    Log.Add(Format('汇总：default=%d / precision=%d / recall=%d 字符', [tot[0], tot[1], tot[2]]));
    Log.Add('已导出 precision_bench.csv');
    Summary := Format('default %d 字符，precision %d 字符，recall %d 字符', [tot[0], tot[1], tot[2]]);
  finally
    parts.Free;
  end;
end;

function RunTrafilaturaScenario(const ScenarioId, Input1, Input2, OutDir: string;
  Facade: TTrafilaturaFacade; Log: TStrings; out Summary: string): Boolean;
var id: string;
begin
  Result := False; Summary := '';
  id := LowerCase(Trim(ScenarioId));
  if id = 'dossier' then Result := RunDossier(Trim(Input1), Facade, Log, OutDir, Summary)
  else if id = 'markdownvault' then Result := RunMarkdownVault(Trim(Input1), Facade, Log, OutDir, Summary)
  else if id = 'linkmatrix' then Result := RunLinkMatrix(Trim(Input1), Trim(Input2), Facade, Log, OutDir, Summary)
  else if id = 'precisionbench' then Result := RunPrecisionBench(Trim(Input1), Facade, Log, OutDir, Summary)
  else begin Summary := 'UNKNOWN_SCENARIO: ' + id; Log.Add(Summary); end;
end;

end.