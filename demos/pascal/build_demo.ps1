# Build the zTrafilatura-LF Pascal demos (Windows PowerShell)
# Usage:
#   powershell -File demos\pascal\build_demo.ps1
# Optional: -Lazbuild "<path to lazbuild.exe>", or set LAZBUILD / FPC / DCC64_RSVARS.
# The complete Z core library is bundled in this repository under demos\pascal\zcore and compiled in place.
param(
    [string]$Lazbuild = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path -Parent (Split-Path -Parent $root)

if (-not $Lazbuild) {
    if ($env:LAZBUILD) { $Lazbuild = $env:LAZBUILD }
    else {
        $candidate = Get-ChildItem -Path (Join-Path $env:ProgramFiles 'lazarus') -Filter 'lazbuild.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($candidate) { $Lazbuild = $candidate.FullName }
        else { $cmd = Get-Command lazbuild.exe -ErrorAction SilentlyContinue; if ($cmd) { $Lazbuild = $cmd.Source } }
    }
}
if (-not $Lazbuild) { throw 'lazbuild.exe not found; pass -Lazbuild or set LAZBUILD.' }

if (-not (Test-Path "$root\zcore\Z.Core.pas")) { throw 'Bundled Z core copy missing: demos\pascal\zcore\Z.Core.pas' }
Copy-Item "$repo\clients\pascal\Trafilatura.*.pas" "$root\Common\" -Force
Copy-Item "$repo\clients\pascal\lf\*.pas" "$root\Common\" -Force

if (Test-Path "$repo\deploy") {
    New-Item -ItemType Directory -Force -Path "$root\Binary" | Out-Null
    Get-ChildItem "$repo\deploy\*.dll" | ForEach-Object {
        if (-not (Test-Path "$root\Binary\$($_.Name)")) { Copy-Item $_.FullName "$root\Binary\" }
    }
}

$projects = @(
    '_1510_zTrafilatura_CLI\zTrafilatura_CLI.lpi',
    '_1511_zTrafilatura_Studio\zTrafilatura_Studio.lpi',
    '_1512_zTrafilatura_Reader\zTrafilatura_Reader.lpi',
    '_1513_zTrafilatura_Meta\zTrafilatura_Meta.lpi',
    '_1514_zTrafilatura_LinkFeed\zTrafilatura_LinkFeed.lpi',
    '_1515_zTrafilatura_Batch\zTrafilatura_Batch.lpi',
    '_1516_zTrafilatura_Cleaner\zTrafilatura_Cleaner.lpi',
    '_1517_zTrafilatura_Blob\zTrafilatura_Blob.lpi',
    '_1581_zTrafilatura_ArticleDossier\_1581_zTrafilatura_ArticleDossier.lpi',
    '_1582_zTrafilatura_MarkdownVault\_1582_zTrafilatura_MarkdownVault.lpi',
    '_1583_zTrafilatura_SeoLinkMatrix\_1583_zTrafilatura_SeoLinkMatrix.lpi',
    '_1584_zTrafilatura_PrecisionBench\_1584_zTrafilatura_PrecisionBench.lpi'
)
Push-Location $root
try {
    foreach ($p in $projects) {
        & $Lazbuild $p | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "lazbuild failed: $p" }
    }
    $rsvars = $env:DCC64_RSVARS
    if (-not $rsvars) {
        $studioRoot = Join-Path ${env:ProgramFiles(x86)} 'Embarcadero\Studio'
        if (Test-Path $studioRoot) {
            $candidate = Get-ChildItem -Path $studioRoot -Directory -ErrorAction SilentlyContinue |
                Sort-Object Name -Descending |
                ForEach-Object { Join-Path $_.FullName 'bin\rsvars.bat' } |
                Where-Object { Test-Path $_ } |
                Select-Object -First 1
            if ($candidate) { $rsvars = $candidate }
        }
    }
    if ($rsvars -and (Test-Path $rsvars)) {
        $dpr = Join-Path $root '_1518_zTrafilatura_DelphiCompat'
        New-Item -ItemType Directory -Force -Path "$root\Temp\dcu\_1518_zTrafilatura_DelphiCompat" | Out-Null
        Copy-Item "$root\zcore\Z.MD5_*.obj" $dpr -Force -ErrorAction SilentlyContinue
        $cmd = 'call "' + $rsvars + '" >nul && cd /d "' + $dpr + '" && dcc64 -B -Q -U"..\Common;..\zcore" -I"..\Common;..\zcore" -NSSystem -E"..\Binary" -NU"..\Temp\dcu\_1518_zTrafilatura_DelphiCompat" zTrafilatura_Compat.dpr'
        cmd /c $cmd | Out-Host
        if ($LASTEXITCODE -ne 0) { throw 'dcc64 failed: 1518 Delphi compatibility demo' }
    } else {
        Write-Host 'Delphi compiler not found; skipped 1518 compatibility demo.'
    }
    Write-Host 'BUILD_OK'
} finally {
    Pop-Location
}