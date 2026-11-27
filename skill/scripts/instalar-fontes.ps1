# Motion Forge font fetcher: downloads dafont families into <Projeto>\assets\fonts\<codigo>\ and optionally installs for the current Windows user (only with user permission).
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File instalar-fontes.ps1 -Fontes space_grotesk,jetbrains_mono -Projeto "C:\path\to\workspace" [-Instalar]
# Output: one JSON line per requested font code { codigo, ok, familia, instalada, arquivos[] }.

param(
  [Parameter(Mandatory)][string[]]$Fontes,
  [Parameter(Mandatory)][Alias('Project')][string]$Projeto,
  [Alias('Install')][switch]$Instalar
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.Drawing

$tmp = Join-Path $env:TEMP ('mf_fonts_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$userFonts = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
New-Item -ItemType Directory -Force -Path $userFonts | Out-Null
$regPath = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'

foreach ($cod in ($Fontes -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })) {
  try {
    if ($cod -notmatch '^[a-z0-9_]+$') {
      throw "Invalid font code: $cod"
    }
    $zip = Join-Path $tmp "$cod.zip"
    $extractDir = Join-Path $tmp $cod
    Invoke-WebRequest -Uri "https://dl.dafont.com/dl/?f=$cod" -OutFile $zip -UseBasicParsing -TimeoutSec 60
    Expand-Archive -LiteralPath $zip -DestinationPath $extractDir -Force

    $files = Get-ChildItem -LiteralPath $extractDir -Recurse -File -Include *.ttf, *.otf |
      Where-Object { $_.FullName -notmatch '__MACOSX' }
    if (-not $files) {
      throw 'Archive contains no .ttf or .otf font files.'
    }

    $dest = Join-Path $Projeto "assets\fonts\$cod"
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    $outFiles = @()
    $familyName = $null

    foreach ($file in $files) {
      Copy-Item -LiteralPath $file.FullName -Destination $dest -Force
      $pfc = New-Object System.Drawing.Text.PrivateFontCollection
      $pfc.AddFontFile($file.FullName)
      $fam = $pfc.Families[0].Name
      $pfc.Dispose()
      if (-not $familyName) { $familyName = $fam }

      $outFiles += [pscustomobject]@{
        arquivo = "assets/fonts/$cod/$($file.Name)"
        familia = $fam
      }

      if ($Instalar) {
        $userTarget = Join-Path $userFonts $file.Name
        Copy-Item -LiteralPath $file.FullName -Destination $userTarget -Force
        $fontType = if ($file.Extension -eq '.otf') { 'OpenType' } else { 'TrueType' }
        $regName = "$fam $([IO.Path]::GetFileNameWithoutExtension($file.Name)) ($fontType)"
        New-ItemProperty -Path $regPath -Name $regName -Value $userTarget -PropertyType String -Force | Out-Null
      }
    }

    [pscustomobject]@{
      codigo    = $cod
      ok        = $true
      familia   = $familyName
      instalada = [bool]$Instalar
      arquivos  = $outFiles
    } | ConvertTo-Json -Compress -Depth 4
  } catch {
    [pscustomobject]@{
      codigo = $cod
      ok     = $false
      erro   = $_.Exception.Message
    } | ConvertTo-Json -Compress
  }
}

Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
