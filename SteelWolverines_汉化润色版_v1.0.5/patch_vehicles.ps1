# Steel Wolverines locale companion: localize four raw 'worn' display names in editable GameData.
# The gettext file has entries for them, but build 0.8.6.2 renders these data names directly.
# This script is deliberately narrow: it edits only 5 known display strings in vehicles.json,
# never reads saves, keeps a byte-exact backup and can reverse its change.
param(
    [ValidateSet('Install','Uninstall')][string]$Mode = 'Install',
    [string]$LocaleDir = '',
    [string]$GameDir = ''
)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
if ([string]::IsNullOrWhiteSpace($LocaleDir)) {
    $LocaleDir = Join-Path $env:APPDATA 'Godot\app_userdata\Steel Wolverines- Modern Armored Combat\locale'
}
$pairs = @(
    @{ Old = '"type": "Kontakt-1 (worn)"'; New = '"type": "Kontakt-1（磨损型）"'; Expected = 1 },
    @{ Old = '"name": "2A42 30mm Autocannon (worn)"'; New = '"name": "2A42 30毫米机炮（磨损型）"'; Expected = 2 },
    @{ Old = '"name": "9M113 Konkurs ATGM (worn)"'; New = '"name": "9M113 Konkurs ATGM（磨损型）"'; Expected = 1 },
    @{ Old = '"name": "AGS-30 30mm Grenade Launcher (worn)"'; New = '"name": "AGS-30 30毫米榴弹发射器（磨损型）"'; Expected = 1 }
)

function Find-GameDir {
    $candidates = New-Object 'System.Collections.Generic.List[string]'
    if (-not [string]::IsNullOrWhiteSpace($GameDir)) { $candidates.Add($GameDir) }
    if (-not [string]::IsNullOrWhiteSpace($env:STEEL_WOLVERINES_DIR)) { $candidates.Add($env:STEEL_WOLVERINES_DIR) }
    $steamRoots = New-Object 'System.Collections.Generic.List[string]'
    foreach ($key in @('HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam','HKLM:\SOFTWARE\Valve\Steam')) {
        try {
            $props = Get-ItemProperty -Path $key -ErrorAction Stop
            foreach ($prop in @('SteamPath','InstallPath')) {
                if ($props.PSObject.Properties.Name -contains $prop) {
                    $raw = [string]$props.$prop
                    if (-not [string]::IsNullOrWhiteSpace($raw)) { $steamRoots.Add(($raw -replace '/','\')) }
                }
            }
        } catch {}
    }
    $steamRoots.Add('C:\Program Files (x86)\Steam')
    $steamRoots.Add('C:\Program Files\Steam')
    foreach ($root in ($steamRoots | Select-Object -Unique)) {
        if (Test-Path -LiteralPath $root) {
            $candidates.Add((Join-Path $root 'steamapps\common\Steel Wolverines Modern Armored Combat'))
            $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf) {
                try {
                    $vdfText = [IO.File]::ReadAllText($vdf)
                    foreach ($m in [regex]::Matches($vdfText, '"path"\s+"([^"]+)"')) {
                        $lib = $m.Groups[1].Value -replace '\\\\','\' -replace '/','\'
                        $candidates.Add((Join-Path $lib 'steamapps\common\Steel Wolverines Modern Armored Combat'))
                    }
                } catch {}
            }
        }
    }
    foreach ($c in ($candidates | Select-Object -Unique)) {
        if ([string]::IsNullOrWhiteSpace($c)) { continue }
        $v = Join-Path $c 'GameData\data\vehicles.json'
        if ((Test-Path -LiteralPath $v -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $c 'SteelWolverines.exe') -PathType Leaf)) {
            return (Resolve-Path -LiteralPath $c).Path
        }
    }
    return $null
}

function Get-Count([string]$Text, [string]$Needle) {
    return [regex]::Matches($Text, [regex]::Escape($Needle)).Count
}

$backupDir = Join-Path $LocaleDir 'compat-backup'
$backup = Join-Path $backupDir 'vehicles.json.original.bak'
$game = Find-GameDir

if ($Mode -eq 'Uninstall') {
    if (Test-Path -LiteralPath $backup -PathType Leaf) {
        if (-not $game) { Write-Warning 'Compatibility backup exists, but the game directory could not be located. Restore it manually: ' + $backup; exit 2 }
        $data = Join-Path $game 'GameData\data\vehicles.json'
        Copy-Item -LiteralPath $backup -Destination $data -Force
        Remove-Item -LiteralPath $backup -Force
        Write-Output 'Restored original GameData vehicles.json (compatibility display patch removed).'
        exit 0
    }
    if (-not $game) { Write-Output 'No compatibility backup found; nothing to restore.'; exit 0 }
    $data = Join-Path $game 'GameData\data\vehicles.json'
    $text = [IO.File]::ReadAllText($data, $utf8)
    $oldTotal = 0; $newTotal = 0
    foreach ($pair in $pairs) { $oldTotal += (Get-Count $text $pair.Old); $newTotal += (Get-Count $text $pair.New) }
    if ($oldTotal -eq 5 -and $newTotal -eq 0) { Write-Output 'GameData vehicles.json is already original; nothing to restore.'; exit 0 }
    if ($newTotal -eq 5 -and $oldTotal -eq 0) {
        foreach ($pair in $pairs) { $text = $text.Replace($pair.New, $pair.Old) }
        [IO.File]::WriteAllText($data, $text, $utf8)
        Write-Output 'Removed compatibility display wording from vehicles.json.'
        exit 0
    }
    Write-Warning 'vehicles.json does not match the supported build; no changes were made.'
    exit 2
}

if (-not $game) { Write-Warning 'Game directory not found. Locale installed; compatibility wording patch skipped. Set STEEL_WOLVERINES_DIR or copy the game path into the optional parameter.'; exit 2 }
$data = Join-Path $game 'GameData\data\vehicles.json'
$text = [IO.File]::ReadAllText($data, $utf8)
$oldTotal = 0; $newTotal = 0
foreach ($pair in $pairs) { $oldTotal += (Get-Count $text $pair.Old); $newTotal += (Get-Count $text $pair.New) }
if ($oldTotal -eq 0 -and $newTotal -eq 5) { Write-Output 'Compatibility display wording is already installed.'; exit 0 }
if ($oldTotal -ne 5 -or $newTotal -ne 0) { Write-Warning 'vehicles.json is not the original 0.8.6.2 layout (or was changed by another mod). Locale installed; compatibility wording patch was not applied.'; exit 2 }
if (-not (Test-Path -LiteralPath $LocaleDir)) { New-Item -ItemType Directory -Path $LocaleDir -Force | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Path $backupDir -Force | Out-Null }
try {
    if (-not (Test-Path -LiteralPath $backup -PathType Leaf)) { Copy-Item -LiteralPath $data -Destination $backup }
    $patched = $text
    foreach ($pair in $pairs) {
        $n = Get-Count $patched $pair.Old
        if ($n -ne $pair.Expected) { throw ('Unexpected occurrence count for: ' + $pair.Old) }
        $patched = $patched.Replace($pair.Old, $pair.New)
    }
    $parsed = ConvertFrom-Json -InputObject $patched
    if ($null -eq $parsed) { throw 'Patched JSON did not parse.' }
    [IO.File]::WriteAllText($data, $patched, $utf8)
    Write-Output 'Applied compatibility display wording to 5 data fields (4 worn items); original backed up under locale compat-backup.'
    exit 0
} catch {
    Write-Warning ('Compatibility wording patch failed: ' + $_.Exception.Message)
    if (Test-Path -LiteralPath $backup -PathType Leaf) { Copy-Item -LiteralPath $backup -Destination $data -Force }
    exit 1
}
