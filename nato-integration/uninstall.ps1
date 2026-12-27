# Remove the NATO/Canada/Latvia integration add-on and restore Cpt-Ryo v1.0.5 state.
# Restores the three original PCK entries, the base zh.po, and mod locale/title.
# Does not rewind campaign progress or restore the campaign save; see README.
param(
    [string]$GameDir = '',
    [string]$LocaleDir = '',
    [string]$WorkshopDir = '',
    [string]$BackupDir = ''
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$manifest = [IO.File]::ReadAllText((Join-Path $here 'payload\manifest.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$baseSize = [long]$manifest.base.pckSize
$baseHash = [string]$manifest.base.pckSha256
$patchedHash = [string]$manifest.patched.pckSha256
function Get-Sha256([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
function Get-Md5Hex([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash.ToLowerInvariant() }
function Get-Md5Bytes([byte[]]$Bytes) { $m=[Security.Cryptography.MD5]::Create(); try { return ,$m.ComputeHash($Bytes) } finally { $m.Dispose() } }
function Find-GameDir {
    $c = @()
    if (-not [string]::IsNullOrWhiteSpace($GameDir)) { $c += $GameDir }
    if (-not [string]::IsNullOrWhiteSpace($env:STEEL_WOLVERINES_DIR)) { $c += $env:STEEL_WOLVERINES_DIR }
    $steamRoots = @()
    foreach ($key in @('HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam','HKLM:\SOFTWARE\Valve\Steam')) {
        try { $p = Get-ItemProperty -Path $key -ErrorAction Stop; foreach ($prop in @('SteamPath','InstallPath')) { if ($p.PSObject.Properties.Name -contains $prop) { $raw=[string]$p.$prop; if (-not [string]::IsNullOrWhiteSpace($raw)) { $steamRoots += ($raw -replace '/','\') } } } } catch {}
    }
    $steamRoots += 'C:\Program Files (x86)\Steam'; $steamRoots += 'C:\Program Files\Steam'
    foreach ($root in ($steamRoots | Select-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        $c += (Join-Path $root 'steamapps\common\Steel Wolverines Modern Armored Combat')
        $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) { try { $txt=[IO.File]::ReadAllText($vdf); foreach ($m in [regex]::Matches($txt,'"path"\s+"([^"]+)"')) { $lib=$m.Groups[1].Value -replace '\\\\','\' -replace '/','\'; $c += (Join-Path $lib 'steamapps\common\Steel Wolverines Modern Armored Combat') } } catch {} }
    }
    foreach ($x in ($c | Select-Object -Unique)) { if ([string]::IsNullOrWhiteSpace($x)) { continue }; if ((Test-Path -LiteralPath (Join-Path $x 'SteelWolverines.pck') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $x 'SteelWolverines.exe') -PathType Leaf)) { return (Resolve-Path -LiteralPath $x).Path } }
    return $null
}
if (Get-Process -Name SteelWolverines -ErrorAction SilentlyContinue) { Write-Host 'Close SteelWolverines before uninstalling.' -ForegroundColor Yellow; exit 1 }
$game = Find-GameDir
if (-not $game) { Write-Host 'Game directory not found. Pass -GameDir or set STEEL_WOLVERINES_DIR.'; exit 1 }
$pck = Join-Path $game 'SteelWolverines.pck'
if ([string]::IsNullOrWhiteSpace($LocaleDir)) { $LocaleDir = Join-Path $env:APPDATA 'Godot\app_userdata\Steel Wolverines- Modern Armored Combat\locale' }
if ([string]::IsNullOrWhiteSpace($WorkshopDir)) { $steamApps = Split-Path (Split-Path $game -Parent) -Parent; $WorkshopDir = Join-Path $steamApps 'workshop\content\5112150' }
if ([string]::IsNullOrWhiteSpace($BackupDir)) { $BackupDir = Join-Path $LocaleDir 'compat-backup\nato-integration' }
$hash = Get-Sha256 $pck
if ($hash -eq $baseHash) { Write-Host 'PCK is already at Cpt-Ryo v1.0.5; nothing to remove.'; exit 0 }
if ($hash -ne $patchedHash) { Write-Host 'PCK is not the installed NATO integration state; no files changed.'; exit 2 }
if (-not (Test-Path -LiteralPath $BackupDir -PathType Container)) { Write-Host ('Backup directory missing: ' + $BackupDir); exit 2 }

$fs = [IO.File]::Open($pck,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try {
    $br=New-Object IO.BinaryReader($fs); $fs.Position=0; $h=$br.ReadBytes(0x70); $fileBase=[BitConverter]::ToUInt64($h,24); $dirOffset=[BitConverter]::ToUInt64($h,32)
    $fs.Position=[long]$dirOffset; $count=$br.ReadUInt32(); $records=@{}
    for ($i=0; $i -lt $count; $i++) {
        $plen=$br.ReadUInt32(); $name=[Text.Encoding]::UTF8.GetString($br.ReadBytes([int]$plen)).TrimEnd([char]0); $off=$br.ReadUInt64(); $size=$br.ReadUInt64(); $md5Pos=$fs.Position; $br.ReadBytes(16) | Out-Null; $br.ReadUInt32() | Out-Null
        $records[$name]=@{ offset=$off; size=$size; md5Pos=$md5Pos }
    }
    foreach ($e in $manifest.entries) {
        $rec=$records[[string]$e.path]; if ($null -eq $rec) { throw ('PCK lacks target: ' + $e.path) }
        $bp = Join-Path $BackupDir ([string]$e.path -replace '.*/','')
        if (-not (Test-Path -LiteralPath $bp -PathType Leaf)) { throw ('Backup missing: ' + $bp) }
        $bytes=[IO.File]::ReadAllBytes($bp)
        if ($bytes.Length -ne [long]$e.size -or (Get-Md5Hex $bp) -ne [string]$e.originalMd5) { throw ('Backup does not match the v1.0.5 original: ' + $e.path) }
        $fs.Position=[long]($fileBase+$rec.offset); $fs.Write($bytes,0,$bytes.Length); $md5=Get-Md5Bytes $bytes; $fs.Position=[long]$rec.md5Pos; $fs.Write($md5,0,16)
    }
    $fs.Flush($true)
} finally { $fs.Dispose() }
$now = Get-Sha256 $pck
if ($now -ne $baseHash -or (Get-Item -LiteralPath $pck).Length -ne $baseSize) { Write-Host 'PCK restore hash mismatch; reinstall Cpt-Ryo v1.0.5.' -ForegroundColor Red; exit 3 }
Write-Host 'PCK restored to Cpt-Ryo v1.0.5.'

$baseZh = Join-Path $BackupDir 'zh.po'
if (Test-Path -LiteralPath $baseZh -PathType Leaf) { Copy-Item -LiteralPath $baseZh -Destination (Join-Path $LocaleDir 'zh.po') -Force; Write-Host 'Base zh.po restored.' }
foreach ($m in $manifest.mods) {
    $md = Join-Path $WorkshopDir ([string]$m.id)
    $po = Join-Path $BackupDir ('mod_' + [string]$m.id + '_zh.po')
    if (Test-Path -LiteralPath $po -PathType Leaf) { Copy-Item -LiteralPath $po -Destination (Join-Path $md 'locale\zh.po') -Force }
    $mj = Join-Path $BackupDir ('mod_' + [string]$m.id + '.json')
    if (Test-Path -LiteralPath $mj -PathType Leaf) { Copy-Item -LiteralPath $mj -Destination (Join-Path $md 'mod.json') -Force }
}
Write-Host 'Mod locale/titles restored.'
Write-Host 'Save was not rewound; campaign progress and the Leopard/support migration remain.'
Write-Host 'NATO integration removed. You can now upgrade or uninstall Cpt-Ryo v1.0.5 normally.'
