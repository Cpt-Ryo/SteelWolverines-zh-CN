# NATO / Canada / Latvia campaign integration add-on for Cpt-Ryo v1.0.5.
# Requires Cpt-Ryo v1.0.5 already installed. Does not include or replace the base translation.
# Replaces three original PCK entries in place (same size), appends 22 new zh.po keys, installs
# Canada/Latvia mod localization, and optionally migrates an existing campaign save.
# All scripts and output are ASCII. Base PCK and user zh.po are hash-checked before any write.
param(
    [string]$GameDir = '',
    [string]$LocaleDir = '',
    [string]$SavePath = '',
    [string]$WorkshopDir = '',
    [string]$BackupDir = ''
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$payload = Join-Path $here 'payload'
$manifestPath = Join-Path $payload 'manifest.json'
if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { Write-Host 'Missing payload/manifest.json'; exit 1 }
$manifest = [IO.File]::ReadAllText($manifestPath, [Text.Encoding]::UTF8) | ConvertFrom-Json
if ($manifest.schema -ne 'steel-wolverines-nato-integration-v1') { Write-Host 'Unsupported manifest schema.'; exit 1 }
$baseSize = [long]$manifest.base.pckSize
$baseHash = [string]$manifest.base.pckSha256
$patchedSize = [long]$manifest.patched.pckSize
$patchedHash = [string]$manifest.patched.pckSha256
$baseLocaleHash = [string]$manifest.base.localeZhSha256
$baseLocaleSize = [long]$manifest.base.localeZhSize

function Get-Sha256([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
function Get-Md5Bytes([byte[]]$Bytes) { $m=[Security.Cryptography.MD5]::Create(); try { return ,$m.ComputeHash($Bytes) } finally { $m.Dispose() } }
function Get-Md5Hex([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash.ToLowerInvariant() }
function Read-Exact($Stream, [byte[]]$Buffer, [int]$Count) { $done=0; while ($done -lt $Count) { $n=$Stream.Read($Buffer,$done,$Count-$done); if ($n -le 0) { throw 'Unexpected end of file.' }; $done += $n } }
function Find-GameDir {
    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($GameDir)) { $candidates += $GameDir }
    if (-not [string]::IsNullOrWhiteSpace($env:STEEL_WOLVERINES_DIR)) { $candidates += $env:STEEL_WOLVERINES_DIR }
    $steamRoots = @()
    foreach ($key in @('HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam','HKLM:\SOFTWARE\Valve\Steam')) {
        try { $p = Get-ItemProperty -Path $key -ErrorAction Stop; foreach ($prop in @('SteamPath','InstallPath')) { if ($p.PSObject.Properties.Name -contains $prop) { $raw=[string]$p.$prop; if (-not [string]::IsNullOrWhiteSpace($raw)) { $steamRoots += ($raw -replace '/','\') } } } } catch {}
    }
    $steamRoots += 'C:\Program Files (x86)\Steam'
    $steamRoots += 'C:\Program Files\Steam'
    foreach ($root in ($steamRoots | Select-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        $candidates += (Join-Path $root 'steamapps\common\Steel Wolverines Modern Armored Combat')
        $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            try { $txt=[IO.File]::ReadAllText($vdf); foreach ($m in [regex]::Matches($txt,'"path"\s+"([^"]+)"')) { $lib=$m.Groups[1].Value -replace '\\\\','\' -replace '/','\'; $candidates += (Join-Path $lib 'steamapps\common\Steel Wolverines Modern Armored Combat') } } catch {}
        }
    }
    foreach ($c in ($candidates | Select-Object -Unique)) {
        if ([string]::IsNullOrWhiteSpace($c)) { continue }
        if ((Test-Path -LiteralPath (Join-Path $c 'SteelWolverines.pck') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $c 'SteelWolverines.exe') -PathType Leaf)) { return (Resolve-Path -LiteralPath $c).Path }
    }
    return $null
}
function Read-PckEntryInfo([string]$Pck, [string]$EntryPath) {
    $fs=[IO.File]::Open($Pck,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
    try {
        $br=New-Object IO.BinaryReader($fs); $fs.Position=0; $h=$br.ReadBytes(0x70)
        if ([Text.Encoding]::ASCII.GetString($h,0,4) -ne 'GDPC') { throw 'Not a Godot PCK.' }
        $fileBase=[BitConverter]::ToUInt64($h,24); $dirOffset=[BitConverter]::ToUInt64($h,32)
        $fs.Position=[long]$dirOffset; $count=$br.ReadUInt32(); $found=$null
        for ($i=0; $i -lt $count; $i++) {
            $plen=$br.ReadUInt32(); $name=[Text.Encoding]::UTF8.GetString($br.ReadBytes([int]$plen)).TrimEnd([char]0)
            $off=$br.ReadUInt64(); $size=$br.ReadUInt64(); $md5Pos=$fs.Position; $md5=([BitConverter]::ToString($br.ReadBytes(16))).Replace('-','').ToLowerInvariant(); $flags=$br.ReadUInt32()
            if ($name -eq $EntryPath) { $found=@{ fileBase=$fileBase; offset=$off; size=$size; md5Pos=$md5Pos; md5=$md5; flags=$flags } }
        }
        if ($null -eq $found) { throw ("PCK lacks entry: " + $EntryPath) }
        return $found
    } finally { $fs.Dispose() }
}

if (Get-Process -Name SteelWolverines -ErrorAction SilentlyContinue) { Write-Host 'Close SteelWolverines before installing.' -ForegroundColor Yellow; exit 1 }
$game = Find-GameDir
if (-not $game) { Write-Host 'Game directory not found. Pass -GameDir or set STEEL_WOLVERINES_DIR.'; exit 1 }
$pck = Join-Path $game 'SteelWolverines.pck'
if (-not (Test-Path -LiteralPath $pck -PathType Leaf)) { Write-Host ('PCK not found: ' + $pck); exit 1 }
if ([string]::IsNullOrWhiteSpace($LocaleDir)) { $LocaleDir = Join-Path $env:APPDATA 'Godot\app_userdata\Steel Wolverines- Modern Armored Combat\locale' }
if ([string]::IsNullOrWhiteSpace($SavePath)) { $SavePath = Join-Path (Split-Path $LocaleDir -Parent) 'campaign_save.json' }
if ([string]::IsNullOrWhiteSpace($WorkshopDir)) { $steamApps = Split-Path (Split-Path $game -Parent) -Parent; $WorkshopDir = Join-Path $steamApps 'workshop\content\5112150' }
if ([string]::IsNullOrWhiteSpace($BackupDir)) { $BackupDir = Join-Path $LocaleDir 'compat-backup\nato-integration' }

$hash = Get-Sha256 $pck
if ($hash -eq $patchedHash) { Write-Host 'NATO integration is already installed on this PCK. Nothing written.'; exit 0 }
if ($hash -ne $baseHash -or (Get-Item -LiteralPath $pck).Length -ne $baseSize) {
    Write-Host 'PCK is not Cpt-Ryo v1.0.5. Install/upgrade Cpt-Ryo v1.0.5 first; no files were changed.' -ForegroundColor Red
    Write-Host ('Expected v1.0.5: ' + $baseHash + ' / ' + $baseSize)
    Write-Host ('Actual:        ' + $hash + ' / ' + (Get-Item -LiteralPath $pck).Length)
    exit 2
}
$zhPath = Join-Path $LocaleDir 'zh.po'
if (-not (Test-Path -LiteralPath $zhPath -PathType Leaf)) { Write-Host 'User zh.po not found. Install Cpt-Ryo v1.0.5 language pack first.'; exit 2 }
if ((Get-Item -LiteralPath $zhPath).Length -ne $baseLocaleSize -or (Get-Sha256 $zhPath) -ne $baseLocaleHash) {
    Write-Host 'User zh.po is not the Cpt-Ryo v1.0.5 language file. Install v1.0.5 first; no files were changed.' -ForegroundColor Red
    exit 2
}
foreach ($m in $manifest.mods) {
    $md = Join-Path $WorkshopDir ([string]$m.id)
    if (-not (Test-Path -LiteralPath (Join-Path $md 'data') -PathType Container)) {
        Write-Host ('Required workshop mod missing: ' + $m.id + ' under ' + $WorkshopDir); exit 2
    }
}
foreach ($e in $manifest.entries) {
    $info = Read-PckEntryInfo $pck ([string]$e.path)
    if ($info.md5 -ne [string]$e.originalMd5 -or [long]$info.size -ne [long]$e.size) {
        Write-Host ('PCK entry is not the expected v1.0.5 file: ' + $e.path); exit 2
    }
}
# verify payload files exist and match manifest md5/size
foreach ($e in $manifest.entries) {
    $p = Join-Path $here ([string]$e.file -replace '/','\')
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { Write-Host ('Missing payload: ' + $e.file); exit 2 }
    if ((Get-Md5Hex $p) -ne [string]$e.patchedMd5 -or (Get-Item -LiteralPath $p).Length -ne [long]$e.size) { Write-Host ('Payload hash mismatch: ' + $e.file); exit 2 }
}
# backup
if (-not (Test-Path -LiteralPath $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
Copy-Item -LiteralPath $zhPath -Destination (Join-Path $BackupDir 'zh.po') -Force
Copy-Item -LiteralPath $SavePath -Destination (Join-Path $BackupDir 'campaign_save.json') -Force -ErrorAction SilentlyContinue
foreach ($m in $manifest.mods) {
    $md = Join-Path $WorkshopDir ([string]$m.id)
    Copy-Item -LiteralPath (Join-Path $md 'locale\zh.po') -Destination (Join-Path $BackupDir ('mod_' + [string]$m.id + '_zh.po')) -Force -ErrorAction SilentlyContinue
    Copy-Item -LiteralPath (Join-Path $md 'mod.json') -Destination (Join-Path $BackupDir ('mod_' + [string]$m.id + '.json')) -Force -ErrorAction SilentlyContinue
}
$meta = [ordered]@{ schema='steel-wolverines-nato-integration-journal-v1'; version=[string]$manifest.version; baseVersion='1.0.5'; basePckSha256=$baseHash; patchedPckSha256=$patchedHash; installedAt=(Get-Date).ToString('o') }
[IO.File]::WriteAllText((Join-Path $BackupDir 'install.json'), (($meta | ConvertTo-Json -Depth 4)), (New-Object Text.UTF8Encoding($false)))

# patch PCK entries in place
$fs = [IO.File]::Open($pck,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try {
    $br=New-Object IO.BinaryReader($fs); $fs.Position=0; $h=$br.ReadBytes(0x70); $fileBase=[BitConverter]::ToUInt64($h,24)
    $fs.Position=0; $hdr=$br.ReadBytes(0x70); $dirOffset=[BitConverter]::ToUInt64($hdr,32); $fs.Position=[long]$dirOffset; $count=$br.ReadUInt32(); $records=@{}
    for ($i=0; $i -lt $count; $i++) {
        $plen=$br.ReadUInt32(); $name=[Text.Encoding]::UTF8.GetString($br.ReadBytes([int]$plen)).TrimEnd([char]0); $off=$br.ReadUInt64(); $size=$br.ReadUInt64(); $md5Pos=$fs.Position; $br.ReadBytes(16) | Out-Null; $br.ReadUInt32() | Out-Null
        $records[$name]=@{ offset=$off; size=$size; md5Pos=$md5Pos }
    }
    foreach ($e in $manifest.entries) {
        $rec=$records[[string]$e.path]; if ($null -eq $rec) { throw ('PCK lacks target: ' + $e.path) }
        $oldBytes=New-Object byte[] ([int]$rec.size); $fs.Position=[long]($fileBase+$rec.offset); [void]$fs.Read($oldBytes,0,$oldBytes.Length)
        [IO.File]::WriteAllBytes((Join-Path $BackupDir ([string]$e.path -replace '.*/','')), $oldBytes)
        $bytes=[IO.File]::ReadAllBytes((Join-Path $here ([string]$e.file -replace '/','\')))
        if ($bytes.Length -ne [long]$e.size) { throw ('Payload size changed: ' + $e.file) }
        $fs.Position=[long]($fileBase+$rec.offset); $fs.Write($bytes,0,$bytes.Length); $md5=Get-Md5Bytes $bytes; $fs.Position=[long]$rec.md5Pos; $fs.Write($md5,0,16)
    }
    $fs.Flush($true)
} finally { $fs.Dispose() }
$nowHash = Get-Sha256 $pck
if ($nowHash -ne $patchedHash -or (Get-Item -LiteralPath $pck).Length -ne $patchedSize) {
    Write-Host 'PCK verification failed after patching. Restore from backups, or reinstall Cpt-Ryo v1.0.5.' -ForegroundColor Red
    exit 3
}
Write-Host 'PCK patched: campaign data + campaign_manager.gdc + generated_campaign.gdc.'

# append 22 story keys to user zh.po
$storyPath = Join-Path $payload 'story_zh.po'
$poText = [IO.File]::ReadAllText($zhPath,[Text.Encoding]::UTF8)
$added = 0
$lines = Get-Content -LiteralPath $storyPath -Encoding UTF8
for ($i=0; $i -lt $lines.Count; $i++) {
    $line = $lines[$i]
    if ($line -match '^msgid "') {
        if ($i+1 -lt $lines.Count -and $lines[$i+1] -match '^msgstr "') {
            if ($poText -notmatch [regex]::Escape($line)) {
                $poText += "`n" + $line + "`n" + $lines[$i+1] + "`n"
                $added++
            }
            $i++
        }
    }
}
[IO.File]::WriteAllText($zhPath, $poText, (New-Object Text.UTF8Encoding($false)))
Write-Host ('Story keys added to user zh.po: ' + $added)

# mod locales and titles
foreach ($m in $manifest.mods) {
    $md = Join-Path $WorkshopDir ([string]$m.id)
    $locale = Join-Path $md 'locale'
    if (-not (Test-Path -LiteralPath $locale)) { New-Item -ItemType Directory -Path $locale -Force | Out-Null }
    Copy-Item -LiteralPath (Join-Path $here ([string]$m.po -replace '/','\')) -Destination (Join-Path $locale 'zh.po') -Force
    $modJson = Join-Path $md 'mod.json'
    $obj = Get-Content -LiteralPath $modJson -Raw -Encoding UTF8 | ConvertFrom-Json
    $obj.name = [string]$m.title
    [IO.File]::WriteAllText($modJson, ($obj | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
}
Write-Host 'Canada/Latvia mod localization and Chinese mod titles installed.'

# save migration (optional)
if (Test-Path -LiteralPath $SavePath -PathType Leaf) {
    & (Join-Path $here 'migrate_save.ps1') -SavePath $SavePath -BackupDir $BackupDir
} else {
    Write-Host 'No existing save; save migration skipped.'
}
Write-Host ''
Write-Host 'NATO integration installed.' -ForegroundColor Green
Write-Host ('Backup: ' + $BackupDir)
Write-Host 'Start the game; the base v1.0.5 translation remains in place, plus the NATO campaign extension.'
