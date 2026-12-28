# Steel Wolverines zh-CN localization: append-only runtime display patch for build 0.8.6.2.
# Installs 17 compiled scripts into an authenticated original PCK v3 by appending aligned data
# and a new directory table, then directing the header to the new directory. Original data and
# the original directory stay intact. The EXE, saves, settings, and game data are never edited.
param(
    [ValidateSet('Install','Uninstall','Status','Recover')][string]$Mode = 'Install',
    [switch]$LanguageOnly,
    [switch]$KeepFullBackup,
    [string]$LocaleDir = '',
    [string]$GameDir = ''
)
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($LocaleDir)) {
    $LocaleDir = Join-Path $env:APPDATA 'Godot\app_userdata\Steel Wolverines- Modern Armored Combat\locale'
}
$manifestPath = Join-Path $PSScriptRoot 'payload\manifest.json'
if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { Write-Warning 'The patch manifest is missing. No PCK was changed.'; exit 1 }
$manifest = [IO.File]::ReadAllText($manifestPath, [Text.Encoding]::UTF8) | ConvertFrom-Json
if ($manifest.schema -ne 'steel-wolverines-append-patch-v1' -or @($manifest.scripts).Count -ne 17) { Write-Warning 'The patch manifest is not supported. No PCK was changed.'; exit 1 }
$expectedOriginal = [string]$manifest.original.sha256
$expectedPatched = [string]$manifest.patched.sha256
$expectedOriginalSize = [long]$manifest.original.size
$expectedPatchedSize = [long]$manifest.patched.size
$expectedOldDir = [long]$manifest.original.dirOffset
$expectedNewDir = [long]$manifest.patched.dirOffset
$expectedFileBase = [long]$manifest.original.fileBase
# Complete-repack builds v1.0.2/v1.0.1 can be replaced only after their original backup is verified.
$previousFullHashes = @('0112a394981e0ae00d25f2819ff7a8152779fe442a742a5a35c6aa5f03807573','1b94090626da5e4de53d8fae4a905c731f8e69baec1abd35a95b87a4d4a047dc')
# v1.0.5, v1.0.4 and v1.0.3 append targets, superseded by this release. A full SHA-256 match authenticates an upgrade rollback.
$previousV105PatchedHash = '98a15529891cec77afc73598ef14dc73cb2d797145857be44d9464f3c20e7056'
$previousV105PatchedSize = [long]845944988
$previousV105NewDir = [long]845290736
$previousV104PatchedHash = '1a8400ea11e6a82a9f2b83f3b988330cb5bfe95bd8d1e9e64eaf4525e0d00bbe'
$previousV104PatchedSize = [long]845944972
$previousV104NewDir = [long]845290720
$previousV103PatchedHash = 'a0d689a11c3f1bd99a9c6ae0186a0e22e3fc22e6c8dfc43f4a15618e31b305c7'
$previousV103PatchedSize = [long]845896812
$previousV103NewDir = [long]845242560
$previousAppendedHashes = @($previousV105PatchedHash, $previousV104PatchedHash, $previousV103PatchedHash)
$backupDir = Join-Path $LocaleDir 'compat-backup'
$journalPath = Join-Path $backupDir 'runtime-append.journal.json'
$fullBackup = Join-Path $backupDir 'SteelWolverines.pck.original.bak'

function Get-Sha256([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
function Align16([long]$Value) { return [long]([Math]::Ceiling([double]$Value / 16.0) * 16) }
function To-Hex([byte[]]$Bytes) { return ([BitConverter]::ToString($Bytes)).Replace('-','').ToLowerInvariant() }
function From-Hex([string]$Hex) { $out = New-Object byte[] ($Hex.Length / 2); for ($i=0; $i -lt $out.Length; $i++) { $out[$i] = [Convert]::ToByte($Hex.Substring($i*2,2),16) }; return ,$out }
function Read-Exact($Stream, [byte[]]$Buffer, [int]$Count) { $done=0; while ($done -lt $Count) { $n=$Stream.Read($Buffer,$done,$Count-$done); if ($n -le 0) { throw 'Unexpected end of file.' }; $done += $n } }
function Write-All($Stream, [byte[]]$Buffer, [int]$Count) { $done=0; while ($done -lt $Count) { $n=$Count-$done; $Stream.Write($Buffer,$done,$n); $done += $n } }
function Find-GameDir {
    $candidates = New-Object 'System.Collections.Generic.List[string]'
    if (-not [string]::IsNullOrWhiteSpace($GameDir)) { $candidates.Add($GameDir) }
    if (-not [string]::IsNullOrWhiteSpace($env:STEEL_WOLVERINES_DIR)) { $candidates.Add($env:STEEL_WOLVERINES_DIR) }
    $steamRoots = New-Object 'System.Collections.Generic.List[string]'
    foreach ($key in @('HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam','HKLM:\SOFTWARE\Valve\Steam')) {
        try { $props = Get-ItemProperty -Path $key -ErrorAction Stop; foreach ($prop in @('SteamPath','InstallPath')) { if ($props.PSObject.Properties.Name -contains $prop) { $raw=[string]$props.$prop; if (-not [string]::IsNullOrWhiteSpace($raw)) { $steamRoots.Add(($raw -replace '/','\')) } } } } catch {}
    }
    $steamRoots.Add('C:\Program Files (x86)\Steam'); $steamRoots.Add('C:\Program Files\Steam')
    foreach ($root in ($steamRoots | Select-Object -Unique)) { if (Test-Path -LiteralPath $root) { $candidates.Add((Join-Path $root 'steamapps\common\Steel Wolverines Modern Armored Combat')); $vdf=Join-Path $root 'steamapps\libraryfolders.vdf'; if (Test-Path -LiteralPath $vdf) { try { $vdfText=[IO.File]::ReadAllText($vdf); foreach ($m in [regex]::Matches($vdfText,'"path"\s+"([^"]+)"')) { $lib=$m.Groups[1].Value -replace '\\\\','\' -replace '/','\'; $candidates.Add((Join-Path $lib 'steamapps\common\Steel Wolverines Modern Armored Combat')) } } catch {} } } }
    foreach ($c in ($candidates | Select-Object -Unique)) { if ([string]::IsNullOrWhiteSpace($c)) { continue }; if ((Test-Path -LiteralPath (Join-Path $c 'SteelWolverines.pck') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $c 'SteelWolverines.exe') -PathType Leaf)) { return (Resolve-Path -LiteralPath $c).Path } }
    return $null
}
function Assert-Payload {
    foreach ($s in $manifest.scripts) {
        $p = Join-Path $PSScriptRoot ([string]$s.file -replace '/','\')
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { throw ('Packaged script is missing: ' + $s.file) }
        if ((Get-Item -LiteralPath $p).Length -ne [long]$s.size) { throw ('Packaged script size mismatch: ' + $s.file) }
        if ((Get-FileHash -LiteralPath $p -Algorithm MD5).Hash.ToLowerInvariant() -ne [string]$s.md5) { throw ('Packaged script MD5 mismatch: ' + $s.file) }
        if ((Get-Sha256 $p) -ne [string]$s.sha256) { throw ('Packaged script SHA-256 mismatch: ' + $s.file) }
    }
}
function Get-GameProcesses { return @(Get-Process -Name 'SteelWolverines' -ErrorAction SilentlyContinue) }
function Write-Journal($Obj) {
    if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Path $backupDir -Force | Out-Null }
    $json = ($Obj | ConvertTo-Json -Depth 6)
    $tmp = $journalPath + '.tmp-' + [guid]::NewGuid().ToString('N')
    [IO.File]::WriteAllText($tmp,$json,(New-Object Text.UTF8Encoding($false)))
    if (Test-Path -LiteralPath $journalPath) { $swap=$journalPath+'.swap'; [IO.File]::Replace($tmp,$journalPath,$swap,$true); if (Test-Path -LiteralPath $swap) { Remove-Item -LiteralPath $swap -Force } } else { Move-Item -LiteralPath $tmp -Destination $journalPath }
}
function Read-Journal { return ([IO.File]::ReadAllText($journalPath,[Text.Encoding]::UTF8) | ConvertFrom-Json) }
function Remove-Journal { if (Test-Path -LiteralPath $journalPath) { Remove-Item -LiteralPath $journalPath -Force } }
function New-Journal([byte[]]$OriginalHeader,[string]$PatchMode,[string]$TempFile) {
    return [ordered]@{ schema='steel-wolverines-append-journal-v1'; state='Preparing'; mode=$PatchMode; tempPath=$TempFile; version='1.0.6'; originalSize=$expectedOriginalSize; originalSha256=$expectedOriginal; patchedSize=$expectedPatchedSize; patchedSha256=$expectedPatched; originalDirOffset=$expectedOldDir; newDirOffset=$expectedNewDir; fileBase=$expectedFileBase; originalHeaderHex=(To-Hex $OriginalHeader) }
}
function Check-Journal($J) {
    if ($J.schema -ne 'steel-wolverines-append-journal-v1' -or $J.originalSha256 -ne $expectedOriginal -or [long]$J.originalSize -ne $expectedOriginalSize -or $J.patchedSha256 -ne $expectedPatched -or [long]$J.newDirOffset -ne $expectedNewDir) { throw 'Undo journal does not match this patch manifest.' }
}
function Remove-JournalTemp($J,[string]$Game) {
    $tp=[string]$J.tempPath; if ([string]::IsNullOrWhiteSpace($tp)) { return }
    if (-not (Test-Path -LiteralPath $tp -PathType Leaf)) { return }
    $full=[IO.Path]::GetFullPath($tp); $g=[IO.Path]::GetFullPath($Game); $parent=[IO.Path]::GetDirectoryName($full); $name=[IO.Path]::GetFileName($full)
    if (-not ($parent -ieq $g) -or -not $name.StartsWith('.SteelWolverines.pck.append-')) { throw 'Journal temp path is outside the expected game directory; it was not deleted.' }
    Remove-Item -LiteralPath $full -Force
}
function Read-Header([string]$Path) {
    $st=[IO.File]::Open($Path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
    try { $h=New-Object byte[] 40; Read-Exact $st $h 40; return ,$h } finally { $st.Dispose() }
}
function Restore-FromJournal([string]$Target,[string]$Game) {
    if (-not (Test-Path -LiteralPath $journalPath -PathType Leaf)) { throw 'No undo journal is available.' }
    $j = Read-Journal; Check-Journal $j; $mode=[string]$j.mode
    if ($mode -notin @('AppendInPlace','AtomicReplace')) { throw 'Undo journal mode is not recognized.' }
    $hash=Get-Sha256 $Target
    if ($mode -eq 'AtomicReplace' -and ($hash -eq $expectedOriginal -or ($previousFullHashes -contains $hash))) { Remove-JournalTemp $j $Game; Remove-Journal; return 'not-committed' }
    if ($hash -eq $expectedOriginal) { Remove-JournalTemp $j $Game; Remove-Journal; return 'already-original' }
    $header = From-Hex ([string]$j.originalHeaderHex); if ($header.Length -lt 40) { throw 'Undo journal header is incomplete.' }
    $stream = $null
    try {
        $stream = [IO.File]::Open($Target,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        if ($stream.Length -lt $expectedOriginalSize) { throw 'The installed PCK is shorter than the recorded original; rollback is not safe.' }
        $now=New-Object byte[] 32; [void]$stream.Seek(0,[IO.SeekOrigin]::Begin); Read-Exact $stream $now 32
        for ($i=0; $i -lt 32; $i++) { if ($now[$i] -ne $header[$i]) { throw 'PCK header prefix changed outside the expected patch; refusing to rollback.' } }
        [void]$stream.Seek(0,[IO.SeekOrigin]::Begin); $stream.Write($header,0,40); $stream.Flush($true)
        $stream.SetLength($expectedOriginalSize); $stream.Flush($true)
    } finally { if ($stream) { $stream.Dispose() } }
    if ((Get-Sha256 $Target) -ne $expectedOriginal) { throw 'Rollback did not reproduce the original PCK hash; journal kept.' }
    Remove-JournalTemp $j $Game; Remove-Journal; return 'rolled-back'
}
function Restore-FromBackup([string]$Target,[string]$Game) {
    if (-not (Test-Path -LiteralPath $fullBackup -PathType Leaf)) { throw 'No full original backup is available.' }
    if ((Get-Sha256 $fullBackup) -ne $expectedOriginal) { throw 'Original PCK backup failed its integrity check; nothing restored from it.' }
    $temp = Join-Path $Game ('.SteelWolverines.pck.restore-' + [guid]::NewGuid().ToString('N')); $swap = Join-Path $Game ('.SteelWolverines.pck.restore-swap-' + [guid]::NewGuid().ToString('N'))
    try {
        Copy-Item -LiteralPath $fullBackup -Destination $temp -Force; if ((Get-Sha256 $temp) -ne $expectedOriginal) { throw 'Restore staging hash mismatch.' }
        [IO.File]::Replace($temp,$Target,$swap,$true); if ((Get-Sha256 $Target) -ne $expectedOriginal) { throw 'Restored PCK hash mismatch.' }
        if (Test-Path -LiteralPath $swap) { Remove-Item -LiteralPath $swap -Force }
    } finally { if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue } }
}
function Restore-AppendedByManifest([string]$Target) {
    $stream=$null
    try {
        $stream=[IO.File]::Open($Target,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        if ($stream.Length -ne $expectedPatchedSize) { throw 'Installed appended PCK length differs from manifest; refusing header rollback.' }
        $h=New-Object byte[] 40; [void]$stream.Seek(0,[IO.SeekOrigin]::Begin); Read-Exact $stream $h 40
        if ([BitConverter]::ToUInt64($h,32) -ne [uint64]$expectedNewDir -or [Text.Encoding]::ASCII.GetString($h,0,4) -ne 'GDPC') { throw 'PCK is not at the expected appended directory offset; refusing header rollback.' }
        $old=[BitConverter]::GetBytes([uint64]$expectedOldDir); [void]$stream.Seek(32,[IO.SeekOrigin]::Begin); $stream.Write($old,0,8); $stream.Flush($true); $stream.SetLength($expectedOriginalSize); $stream.Flush($true)
    } finally { if ($stream) { $stream.Dispose() } }
    if ((Get-Sha256 $Target) -ne $expectedOriginal) { throw 'Could not reproduce the original PCK hash during rollback.' }
}
function Restore-LegacyAppend([string]$Target) {
    # Upgrade only from an exact, hash-authenticated prior appended target. Restore the original header and length.
    $installedHash = Get-Sha256 $Target; $label=''; $priorSize=[long]0; $priorNewDir=[long]0
    if ($installedHash -eq $previousV105PatchedHash) { $label='v1.0.5'; $priorSize=$previousV105PatchedSize; $priorNewDir=$previousV105NewDir }
    elseif ($installedHash -eq $previousV104PatchedHash) { $label='v1.0.4'; $priorSize=$previousV104PatchedSize; $priorNewDir=$previousV104NewDir }
    elseif ($installedHash -eq $previousV103PatchedHash) { $label='v1.0.3'; $priorSize=$previousV103PatchedSize; $priorNewDir=$previousV103NewDir }
    else { throw 'Installed PCK does not match a supported prior append target.' }
    $stream=$null
    try {
        $stream=[IO.File]::Open($Target,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        if ($stream.Length -ne $priorSize) { throw ($label + ' target length mismatch; refusing upgrade rollback.') }
        $h=New-Object byte[] 40; [void]$stream.Seek(0,[IO.SeekOrigin]::Begin); Read-Exact $stream $h 40
        if ([BitConverter]::ToUInt64($h,32) -ne [uint64]$priorNewDir -or [Text.Encoding]::ASCII.GetString($h,0,4) -ne 'GDPC') { throw ('PCK is not at the verified ' + $label + ' appended directory offset; refusing upgrade rollback.') }
        $old=[BitConverter]::GetBytes([uint64]$expectedOldDir); [void]$stream.Seek(32,[IO.SeekOrigin]::Begin); $stream.Write($old,0,8); $stream.Flush($true); $stream.SetLength($expectedOriginalSize); $stream.Flush($true)
    } finally { if ($stream) { $stream.Dispose() } }
    if ((Get-Sha256 $Target) -ne $expectedOriginal) { throw ('Could not reproduce the original PCK hash while preparing the v1.0.6 upgrade from ' + $label + '.') }
}

function Invoke-AppendPCK([string]$Path) {
    $stream=[IO.File]::Open($Path,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try {
        if ($stream.Length -ne $expectedOriginalSize) { throw 'Append source PCK size is not the authenticated original.' }
        $header=New-Object byte[] 40; [void]$stream.Seek(0,[IO.SeekOrigin]::Begin); Read-Exact $stream $header 40
        $magic=[Text.Encoding]::ASCII.GetString($header,0,4); $fileBase=[BitConverter]::ToUInt64($header,24); $oldDir=[BitConverter]::ToUInt64($header,32)
        if ($magic -ne 'GDPC' -or [BitConverter]::ToUInt32($header,4) -ne 3 -or [BitConverter]::ToUInt32($header,20) -ne 2 -or $fileBase -ne [uint64]$expectedFileBase -or $oldDir -ne [uint64]$expectedOldDir) { throw 'Append source is not the authenticated PCK v3 layout.' }
        $dirBytes=[int]$manifest.original.dirBytes; $dir=New-Object byte[] $dirBytes; [void]$stream.Seek($expectedOldDir,[IO.SeekOrigin]::Begin); Read-Exact $stream $dir $dirBytes
        $count=[BitConverter]::ToUInt32($dir,0); if ($count -ne [uint32]$manifest.original.entryCount) { throw 'PCK entry count mismatch.' }
        $newDir=New-Object byte[] $dirBytes; [Array]::Copy($dir,$newDir,$dirBytes); $records=@{}; $q=4
        for ($i=0; $i -lt $count; $i++) {
            if ($q+4 -gt $dirBytes) { throw 'Truncated PCK directory.' }; $sl=[BitConverter]::ToUInt32($dir,$q); $q+=4; if ($sl -gt [uint32]($dirBytes-$q)) { throw 'PCK path exceeds directory.' }
            $nul=[Array]::IndexOf($dir,[byte]0,$q,$sl); $plen=$sl; if ($nul -ge 0) { $plen=$nul-$q }; $p=[Text.Encoding]::UTF8.GetString($dir,$q,$plen); $q+=[int]$sl; if ($q+36 -gt $dirBytes) { throw 'Truncated PCK entry.' }
            $records[$p]=[pscustomobject]@{OffsetPos=$q;SizePos=$q+8;Md5Pos=$q+16;Flags=[BitConverter]::ToUInt32($dir,$q+32)}; $q+=36
        }
        if ($q -ne $dirBytes) { throw 'PCK directory has unexpected trailing bytes.' }
        $cursor=Align16 $expectedOriginalSize; if ($cursor -ne [long]$manifest.scripts[0].absoluteOffset) { throw 'First script offset differs from the reference manifest.' }; $md5=[Security.Cryptography.MD5]::Create()
        foreach ($s in $manifest.scripts) {
            $p=[string]$s.path; if (-not $records.ContainsKey($p)) { throw ('PCK directory lacks target: ' + $p) }; $rec=$records[$p]; if ($rec.Flags -ne 0) { throw ('Target is encrypted or special: ' + $p) }; if ([long]$s.absoluteOffset -ne $cursor) { throw ('Non-deterministic append offset for ' + $p) }
            $bytes=[IO.File]::ReadAllBytes((Join-Path $PSScriptRoot ([string]$s.file -replace '/','\'))); if ($bytes.Length -ne [long]$s.size) { throw ('Payload length changed: ' + $p) }; $digest=$md5.ComputeHash($bytes)
            [Array]::Copy([BitConverter]::GetBytes([uint64]([long]$s.relativeOffset)),0,$newDir,$rec.OffsetPos,8); [Array]::Copy([BitConverter]::GetBytes([uint64]$bytes.Length),0,$newDir,$rec.SizePos,8); [Array]::Copy($digest,0,$newDir,$rec.Md5Pos,16); $cursor=Align16 ($cursor+$bytes.Length)
        }
        $md5.Dispose(); if ($cursor -ne $expectedNewDir -or $cursor -ne [long]$manifest.patched.dirOffset -or ($cursor+$dirBytes) -ne $expectedPatchedSize) { throw 'Appended size differs from the reference manifest.' }
        $padCount=(Align16 $expectedOriginalSize)-$expectedOriginalSize; [void]$stream.Seek($expectedOriginalSize,[IO.SeekOrigin]::Begin); if ($padCount -gt 0) { $stream.Write((New-Object byte[] $padCount),0,$padCount) }
        foreach ($s in $manifest.scripts) { $bytes=[IO.File]::ReadAllBytes((Join-Path $PSScriptRoot ([string]$s.file -replace '/','\'))); $padLen=(Align16 $stream.Position)-$stream.Position; if ($padLen -gt 0) { $stream.Write((New-Object byte[] $padLen),0,[int]$padLen) }; if ($stream.Position -ne [long]$s.absoluteOffset) { throw 'Unexpected data position while appending.' }; $stream.Write($bytes,0,$bytes.Length) }
        $padLen=(Align16 $stream.Position)-$stream.Position; if ($padLen -gt 0) { $stream.Write((New-Object byte[] $padLen),0,[int]$padLen) }; if ($stream.Position -ne $expectedNewDir) { throw 'Unexpected directory position while appending.' }; $stream.Write($newDir,0,$dirBytes); $stream.Flush($true)
        $j=Read-Journal; Check-Journal $j; $j.state='Appended'; Write-Journal $j
        [void]$stream.Seek(32,[IO.SeekOrigin]::Begin); $stream.Write([BitConverter]::GetBytes([uint64]$expectedNewDir),0,8); $stream.Flush($true)
        if ($stream.Length -ne $expectedPatchedSize) { throw 'Patched PCK size mismatch.' }
    } finally { $stream.Dispose() }
    $actual=Get-Sha256 $Path; if ($actual -ne $expectedPatched) { throw ('Patched PCK hash differs from reference: ' + $actual) }
}
function Mark-Installed { $j=Read-Journal; Check-Journal $j; $j.state='Installed'; $j.tempPath=''; Write-Journal $j }
function Show-Note([string]$Message) { Write-Output $Message }

$game = Find-GameDir
if (-not $game) { Write-Warning 'Game directory not found. The PCK was not changed. Set STEEL_WOLVERINES_DIR if the game is in a custom location.'; exit 2 }
$target = Join-Path $game 'SteelWolverines.pck'
if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { Write-Warning 'SteelWolverines.pck was not found. No PCK changes were made.'; exit 2 }

if ($LanguageOnly) { Show-Note 'Language-only mode: the runtime PCK, backup, and undo journal were not changed.'; exit 0 }

if ($Mode -eq 'Status') {
    $hash = Get-Sha256 $target; $label = 'unknown/other'; if ($hash -eq $expectedOriginal) { $label='original 0.8.6.2' } elseif ($hash -eq $expectedPatched) { $label='v1.0.6 append-only patch' } elseif ($hash -eq $previousV105PatchedHash) { $label='v1.0.5 append-only patch (upgrade available)' } elseif ($hash -eq $previousV104PatchedHash) { $label='v1.0.4 append-only patch (upgrade available)' } elseif ($hash -eq $previousV103PatchedHash) { $label='v1.0.3 append-only patch (upgrade available)' } elseif ($previousFullHashes -contains $hash) { $label='older full-repack localization' }
    Show-Note ('PCK: ' + $target); Show-Note ('Size: ' + (Get-Item -LiteralPath $target).Length); Show-Note ('SHA256: ' + $hash); Show-Note ('State: ' + $label); Show-Note ('Undo journal present: ' + (Test-Path -LiteralPath $journalPath -PathType Leaf)); if (Test-Path -LiteralPath $journalPath -PathType Leaf) { try { $jx=Read-Journal; Show-Note ('Journal mode/state: ' + $jx.mode + ' / ' + $jx.state) } catch { Show-Note 'Journal is unreadable.' } }; if (Test-Path -LiteralPath $fullBackup -PathType Leaf) { Show-Note ('Full original backup present: ' + ((Get-Sha256 $fullBackup) -eq $expectedOriginal)) }; exit 0
}

if ($Mode -eq 'Uninstall' -or $Mode -eq 'Recover') {
    if (@(Get-GameProcesses).Count -gt 0) { Write-Warning 'Close SteelWolverines before restoring the PCK.'; exit 2 }
    try {
        $hash=Get-Sha256 $target
        if ($previousAppendedHashes -contains $hash) { Restore-LegacyAppend $target; Remove-Journal; if ((Get-Sha256 $target) -ne $expectedOriginal) { throw 'Verification after prior append rollback failed.' }; Show-Note 'Restored original SteelWolverines.pck byte-for-byte; superseded append-only patch removed.'; exit 0 }
        if ($hash -eq $expectedPatched) {
            if (Test-Path -LiteralPath $journalPath -PathType Leaf) { $result=Restore-FromJournal $target $game } else { Restore-AppendedByManifest $target; $result='rolled-back' }
            if ((Get-Sha256 $target) -ne $expectedOriginal) { throw 'Verification after rollback failed.' }
            Show-Note 'Restored original SteelWolverines.pck byte-for-byte; append-only localization patch removed.'; exit 0
        }
        if (Test-Path -LiteralPath $journalPath -PathType Leaf) {
            $j=Read-Journal; Check-Journal $j
            if ([string]$j.mode -eq 'AtomicReplace') {
                if ($hash -eq $expectedOriginal) { Remove-JournalTemp $j $game; Remove-Journal; Show-Note 'PCK is already the verified original; unfinished staging file was removed.'; exit 0 }
                if ($previousFullHashes -contains $hash) { Remove-JournalTemp $j $game; Remove-Journal; Restore-FromBackup $target $game; if ((Get-Sha256 $target) -ne $expectedOriginal) { throw 'Verification after backup restore failed.' }; Show-Note 'Restored original SteelWolverines.pck from the verified full backup.'; exit 0 }
                Write-Warning 'Unfinished journal refers to an atomic replacement, but the target PCK is unexpected. Nothing was changed.'; exit 2
            }
            if ($hash -eq $expectedOriginal) { Remove-JournalTemp $j $game; Remove-Journal; Show-Note 'PCK is already the verified original; unfinished journal was cleared.'; exit 0 }
            if ($j.mode -eq 'AppendInPlace') { Write-Output 'An interrupted append was detected; restoring the verified original state.'; $result=Restore-FromJournal $target $game; if ((Get-Sha256 $target) -ne $expectedOriginal) { throw 'Verification after journal rollback failed.' }; Show-Note 'Restored original SteelWolverines.pck byte-for-byte.'; exit 0 }
            throw 'Undo journal mode is not recognized.'
        }
        if ($previousFullHashes -contains $hash) { Restore-FromBackup $target $game; if ((Get-Sha256 $target) -ne $expectedOriginal) { throw 'Verification after backup restore failed.' }; Show-Note 'Restored original SteelWolverines.pck from the verified full backup; runtime localization patch removed.'; exit 0 }
        if ($hash -eq $expectedOriginal) { Show-Note 'Runtime PCK is already the verified original.'; exit 0 }
        Write-Warning 'Installed PCK is neither the original, this append-only build, nor a supported older runtime patch. No PCK was changed.'; exit 2
    } catch { Write-Warning ('Runtime PCK restore failed: ' + $_.Exception.Message + ' The original backup, if any, was kept at: ' + $fullBackup); exit 1 }
}

if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Path $backupDir -Force | Out-Null }
try { Assert-Payload } catch { Write-Warning ('Packaged script integrity check failed: ' + $_.Exception.Message + ' No PCK was changed.'); exit 1 }

try {
    $hash=Get-Sha256 $target
    if ($previousAppendedHashes -contains $hash) {
        if (@(Get-GameProcesses).Count -gt 0) { Write-Warning 'Close SteelWolverines before upgrading its PCK. Language files were already installed; PCK was not changed.'; exit 2 }
        $oldLabel = if ($hash -eq $previousV105PatchedHash) { 'v1.0.5' } elseif ($hash -eq $previousV104PatchedHash) { 'v1.0.4' } else { 'v1.0.3' }
        Write-Output ('Detected the verified ' + $oldLabel + ' append-only patch; restoring the original before installing v1.0.6.')
        Restore-LegacyAppend $target; Remove-Journal; $hash=Get-Sha256 $target
        if ($hash -ne $expectedOriginal) { throw ('Upgrade rollback of ' + $oldLabel + ' did not reproduce the original PCK.') }
    }
    if (Test-Path -LiteralPath $journalPath -PathType Leaf) {
        $j=Read-Journal; Check-Journal $j
        if ($hash -eq $expectedPatched) { if ($j.mode -eq 'AtomicReplace') { Remove-JournalTemp $j $game }; Mark-Installed; Show-Note 'Append-only runtime localization patch is already installed.'; exit 0 }
        if ($j.mode -eq 'AtomicReplace') {
            if ($hash -eq $expectedOriginal -or ($previousFullHashes -contains $hash)) { Remove-JournalTemp $j $game; Remove-Journal; Write-Output 'Cleaned an unfinished staging copy; the installed PCK was not changed.' }
            else { Write-Warning 'Unfinished journal exists but the installed PCK is unexpected. Nothing was changed.'; exit 2 }
        } elseif ($j.mode -eq 'AppendInPlace') {
            if ($hash -eq $expectedOriginal) { Remove-Journal }
            else { Write-Output 'An interrupted in-place append was detected; restoring the verified original state first.'; $result=Restore-FromJournal $target $game; $hash=Get-Sha256 $target }
        } else { throw 'Undo journal mode is not recognized.' }
    }
    if ($hash -eq $expectedPatched) { Show-Note 'Append-only runtime localization patch is already installed.'; exit 0 }
    if ($previousFullHashes -contains $hash) {
        if (-not (Test-Path -LiteralPath $fullBackup -PathType Leaf)) { Write-Warning 'Older full-repack localization detected, but its original backup is missing. PCK was not changed.'; exit 2 }
        if ((Get-Sha256 $fullBackup) -ne $expectedOriginal) { Write-Warning 'Original PCK backup failed its integrity check. No upgrade was performed.'; exit 1 }
    } elseif ($hash -ne $expectedOriginal) { Write-Warning 'SteelWolverines.pck is not the supported original 0.8.6.2 file, an earlier full-repack localization, or this append-only build. PCK was not changed; language files alone can still be used.'; exit 2 }
    if (@(Get-GameProcesses).Count -gt 0) { Write-Warning 'Close SteelWolverines before patching its PCK. Language files were already installed; PCK was not changed.'; exit 2 }
    if ($KeepFullBackup -and $hash -eq $expectedOriginal -and -not (Test-Path -LiteralPath $fullBackup -PathType Leaf)) { Copy-Item -LiteralPath $target -Destination $fullBackup -Force; if ((Get-Sha256 $fullBackup) -ne $expectedOriginal) { throw 'Optional full backup failed its integrity check.' } }

    if (Test-Path -LiteralPath $fullBackup -PathType Leaf) {
        # Verified full backup exists (normally upgraded from v1.0.2): patch a same-volume temporary copy and replace atomically. The live PCK stays untouched until the new copy has been fully written and verified.
        if ((Get-Sha256 $fullBackup) -ne $expectedOriginal) { throw 'Verified original backup changed before staging.' }
        $temp=Join-Path $game ('.SteelWolverines.pck.append-' + [guid]::NewGuid().ToString('N')); $swap=Join-Path $game ('.SteelWolverines.pck.swap-' + [guid]::NewGuid().ToString('N')); $switched=$false
        Write-Output 'Using verified original backup to stage the append safely before atomic replacement.'
        Copy-Item -LiteralPath $fullBackup -Destination $temp -Force; if ((Get-Sha256 $temp) -ne $expectedOriginal) { throw 'Staged original copy failed its integrity check.' }
        $header=Read-Header $temp; Write-Journal (New-Journal $header 'AtomicReplace' $temp)
        try {
            Invoke-AppendPCK $temp
            if (@(Get-GameProcesses).Count -gt 0) { throw 'SteelWolverines started while staging; close it and rerun.' }
            [IO.File]::Replace($temp,$target,$swap,$true); $switched=$true
            if ((Get-Sha256 $target) -ne $expectedPatched) { throw 'Installed PCK hash mismatch after atomic replacement.' }
            if (Test-Path -LiteralPath $swap) { Remove-Item -LiteralPath $swap -Force }
            Mark-Installed
            Show-Note ('Installed append-only runtime localization patch by atomic replacement. PCK grew by ' + ($expectedPatchedSize-$expectedOriginalSize) + ' bytes; original resource data remains at its original offsets and the verified original backup was retained.')
            exit 0
        } catch {
            $failure=$_.Exception.Message
            if ($switched -and ((Test-Path -LiteralPath $target -PathType Leaf)) -and ((Get-Sha256 $target) -eq $expectedPatched)) { Show-Note ('Runtime PCK is installed and verified, but final journal update reported: ' + $failure); exit 0 }
            if ($switched) { try { Restore-FromBackup $target $game; Remove-Journal } catch { Write-Warning ('Runtime PCK install failed after replacement: ' + $failure + ' Fallback restore also failed: ' + $_.Exception.Message); exit 1 } } else { if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue }; Remove-Journal }
            Write-Warning ('Runtime PCK install failed: ' + $failure + ' The installed PCK was left as the original or restored from its verified backup.'); exit 1
        }
    }

    # Lightweight first install: no 844 MB backup needed. Journaled two-phase in-place append.
    $header=Read-Header $target; Write-Journal (New-Journal $header 'AppendInPlace' '')
    try { Invoke-AppendPCK $target; Mark-Installed; Show-Note ('Installed append-only runtime localization patch. PCK grew by ' + ($expectedPatchedSize-$expectedOriginalSize) + ' bytes; original resource data and undo information were retained. Run Install with -KeepFullBackup to keep a full original copy.'); exit 0 }
    catch {
        $failure=$_.Exception.Message
        if ((Test-Path -LiteralPath $target -PathType Leaf) -and ((Get-Sha256 $target) -eq $expectedPatched)) { Show-Note ('Runtime PCK is installed and verified, but final journal update reported: ' + $failure); exit 0 }
        try { try { $result=Restore-FromJournal $target $game } catch { if (Test-Path -LiteralPath $fullBackup -PathType Leaf) { Restore-FromBackup $target $game; Remove-Journal } else { throw } }; if ((Get-Sha256 $target) -ne $expectedOriginal) { throw 'Original hash was not restored.' }; Write-Warning ('Runtime PCK install failed: ' + $failure + ' Original state was restored.') } catch { Write-Warning ('Runtime PCK install failed: ' + $failure + ' Automatic rollback also failed: ' + $_.Exception.Message + ' Undo journal kept: ' + $journalPath) }
        exit 1
    }
} catch { Write-Warning ('Runtime PCK install preparation failed: ' + $_.Exception.Message); exit 1 }
