# Downloads free substitute typefaces (Inter, Antonio, Cinzel, Bai Jamjuree, Sorts Mill Goudy; all
# SIL Open Font License 1.1) into Ashita\config\addons\xihq\fonts, where XIHQ's theme loader picks
# them up by face: body.ttf / body-bold.ttf (body text), title.ttf, label.ttf, number.ttf, counter.ttf.
# Absent files keep the system font, so this script only ever adds. Then in game: /addon reload xihq
# Text size (HUD & Windows > Size) enlarges the text without enlarging the elements.
param(
    [string]$AshitaDir = ''
)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

if (-not $AshitaDir -or -not (Test-Path (Join-Path $AshitaDir 'config'))) {
    # This script shipped in addons\xihq\tools: three folders up is the Ashita folder.
    $up = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
    if (Test-Path (Join-Path $up 'config\addons\xihq')) { $AshitaDir = $up }
}
if (-not $AshitaDir -or -not (Test-Path (Join-Path $AshitaDir 'config'))) {
    $kitConfig = 'D:\XIForeverOffline\config.json'
    if (Test-Path $kitConfig) {
        $AshitaDir = (Get-Content $kitConfig -Raw | ConvertFrom-Json).ashita_dir
    }
}
if (-not $AshitaDir -or -not (Test-Path (Join-Path $AshitaDir 'config'))) {
    throw "Ashita folder not found. Pass it: install-fonts.ps1 -AshitaDir 'X:\path\to\Ashita'"
}

$dest = Join-Path $AshitaDir 'config\addons\xihq\fonts'
New-Item -ItemType Directory -Force -Path $dest | Out-Null

# One css2 request per family, with an empty user agent: Google Fonts then serves single static
# .ttf files (a browser agent gets woff2 splits). curl.exe ships with Windows 10+.
$want = @{
    'Inter|400'           = 'body.ttf'
    'Inter|600'           = 'body-bold.ttf'
    'Antonio|600'         = 'title.ttf'
    'Cinzel|700'          = 'label.ttf'
    'Bai Jamjuree|700'    = 'bai-bold.ttf'
    'Sorts Mill Goudy|400' = 'counter.ttf'
}
$queries = @{
    'Inter'            = 'Inter:wght@400;600'
    'Antonio'          = 'Antonio:wght@600'
    'Cinzel'           = 'Cinzel:wght@700'
    'Bai Jamjuree'     = 'Bai+Jamjuree:wght@700'
    'Sorts Mill Goudy' = 'Sorts+Mill+Goudy'
}
$installed = @{}
foreach ($family in $queries.Keys) {
    $cssUrl = 'https://fonts.googleapis.com/css2?family=' + $queries[$family] + '&display=swap'
    $css = (& curl.exe -s -H 'User-Agent:' $cssUrl) -join "`n"
    if ($LASTEXITCODE -ne 0 -or -not $css) { throw "Could not fetch Google Fonts CSS for $family (curl exit $LASTEXITCODE)." }
    foreach ($block in ($css -split '@font-face') | Select-Object -Skip 1) {
        if ($block -notmatch "font-family: '([^']+)'") { continue }
        $fam = $Matches[1]
        if ($block -notmatch 'font-weight: (\d+)') { continue }
        $weight = $Matches[1]
        $key = "$fam|$weight"
        if (-not $want.ContainsKey($key)) { continue }
        if ($block -notmatch 'url\((https://[^)]+\.ttf)\)') { continue }
        $url = $Matches[1]
        $file = Join-Path $dest $want[$key]
        & curl.exe -sL -o $file $url
        if ($LASTEXITCODE -ne 0) { throw "Download failed: $url" }
        $bytes = [IO.File]::ReadAllBytes($file)
        if ($bytes.Length -lt 10000 -or $bytes[0] -ne 0 -or $bytes[1] -ne 1) {
            throw "Downloaded file is not a TTF: $file ($($bytes.Length) bytes)"
        }
        $installed[$key] = $true
        Write-Host "Installed $($want[$key]) ($fam $weight, $([math]::Round($bytes.Length / 1KB)) KB)"
    }
}
$missing = @($want.Keys | Where-Object { -not $installed.ContainsKey($_) })
if ($missing.Count -gt 0) { throw "Not installed (no matching @font-face): $($missing -join ', ')" }

# Numbers are Bai Jamjuree Bold widened x1.55 (tools\widen-font.py, needs Python + fontTools):
# at 1080p FFXIV's parameter numerals are far wider than stock Bai advances. Without Python the
# unwidened Bold is installed instead, with a warning.
$bai = Join-Path $dest 'bai-bold.ttf'
$number = Join-Path $dest 'number.ttf'
$gen = Join-Path $PSScriptRoot 'widen-font.py'
$py = Get-Command python -ErrorAction SilentlyContinue
if ($py -and (Test-Path $gen)) {
    & python $gen $bai $number 1.55
    if ($LASTEXITCODE -ne 0) { throw "widen-font.py failed (exit $LASTEXITCODE)" }
    Write-Host "Generated number.ttf (Bai Jamjuree Bold widened x1.55)"
} else {
    Copy-Item $bai $number -Force
    Write-Host "WARNING: Python/fontTools not found - number.ttf is unwidened Bai Jamjuree Bold. Install Python + fontTools and re-run for the widened cut."
}
Remove-Item $bai -ErrorAction SilentlyContinue

# The fonts' license travels with the note, so the folder stays distributable as-is.
@'
Substitute typefaces in this folder, downloaded by tools\install-fonts.ps1 from Google Fonts.
All are under the SIL Open Font License, Version 1.1 (http://scripts.sil.org/OFL):
  Inter (body, body-bold), Antonio (title), Cinzel (label), Sorts Mill Goudy (counter),
  Bai Jamjuree Bold widened x1.55 by tools\widen-font.py (number; derivative named Bai Jamjuree Wide).
XI HQ carries no fonts of its own; these files were fetched from fonts.google.com.
'@ | Set-Content (Join-Path $dest 'FONTS-NOTICE.txt')

Write-Host "Done. In game: /addon reload xihq - then HUD & Windows > Size > Text size tunes the size."
