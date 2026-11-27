# Motion Forge MP4 validator (requires ffprobe/ffmpeg; without them, inspect duration and frames directly in Motion Forge Studio).
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File conferir.ps1 -Arquivo "out\render.mp4" [-Final] [-Tempos '1.5','4.0','8.5']
#   Default: fast duration, size, and stream metadata check.
#   -Final : full decode check, horizontal contact sheet (.conferencia.jpg), and audio volume stats.

param(
  [Parameter(Mandatory)][Alias('File')][string]$Arquivo,
  [switch]$Final,
  [Alias('Timestamps')][string[]]$Tempos
)

$ErrorActionPreference = 'Continue'
if (-not (Get-Command ffprobe -ErrorAction SilentlyContinue)) {
  'FFPROBE NOT FOUND: inspect duration and frame alignment directly in Motion Forge Studio.'
  exit 0
}

if (-not (Test-Path -LiteralPath $Arquivo -PathType Leaf)) {
  Write-Error "File not found: $Arquivo"
  exit 1
}

$info = ffprobe -v error -show_entries stream=codec_type,width,height,r_frame_rate:format=duration -of compact $Arquivo
$durRaw = ffprobe -v error -show_entries format=duration -of csv=p=0 $Arquivo
$dur = [double]::Parse($durRaw, [Globalization.CultureInfo]::InvariantCulture)
"{0} | {1:N1} MB | {2:N2} s" -f (Split-Path $Arquivo -Leaf), ((Get-Item -LiteralPath $Arquivo).Length / 1MB), $dur
$info | Where-Object { $_ -match 'stream' } | ForEach-Object { '  ' + $_ }

if (-not $Final) { exit 0 }

ffmpeg -v error -i $Arquivo -f null - 2>&1 | Select-Object -First 3 | ForEach-Object { '  ERR: ' + $_ }
"  decode: $(if ($LASTEXITCODE -eq 0) { 'ok' } else { 'FAILED' })"

if (-not $Tempos) {
  $Tempos = @(.15, .4, .65, .9) | ForEach-Object {
    ($dur * $_).ToString('0.00', [Globalization.CultureInfo]::InvariantCulture)
  }
}

$tmpDir = Join-Path ([IO.Path]::GetTempPath()) ('mf_check_' + [guid]::NewGuid().ToString('N').Substring(0, 6))
New-Item -ItemType Directory -Path $tmpDir | Out-Null
$inputs = @()
foreach ($s in $Tempos) {
  $frameFile = Join-Path $tmpDir "f_$s.jpg"
  ffmpeg -loglevel error -y -ss $s -i $Arquivo -frames:v 1 -vf "scale=360:640:force_original_aspect_ratio=decrease" $frameFile
  if (Test-Path -LiteralPath $frameFile -PathType Leaf) {
    $inputs += '-i'
    $inputs += $frameFile
  }
}

if ($inputs.Count -gt 0) {
  $sheet = [IO.Path]::ChangeExtension($Arquivo, '.conferencia.jpg')
  $frameCount = $inputs.Count / 2
  ffmpeg -loglevel error -y @inputs -filter_complex "hstack=inputs=$frameCount" $sheet
  "  frames: $sheet"
}

$vol = ffmpeg -hide_banner -i $Arquivo -af volumedetect -vn -f null NUL 2>&1 |
  Select-String 'mean_volume|max_volume' |
  ForEach-Object { ($_ -split '\] ')[1] }
if ($vol) {
  '  audio: ' + ($vol -join ' | ')
} else {
  '  audio: no audio stream'
}

Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
exit 0
