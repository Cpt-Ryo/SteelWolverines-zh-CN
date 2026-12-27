# NATO integration add-on: migrate an existing campaign save.
#  - move Canadian Leopards out of additional_slots into empty platoon_tanks slots
#  - add the 15 Canada/Latvia off-map support IDs to artillery_unlocked
# Safe to run repeatedly. Backups are written before changes.
param(
    [string]$SavePath = '',
    [string]$BackupDir = '',
    [switch]$AllowRunning
)
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($SavePath)) {
    $SavePath = Join-Path $env:APPDATA 'Godot\app_userdata\Steel Wolverines- Modern Armored Combat\campaign_save.json'
}
if (-not $AllowRunning -and (Get-Process -Name SteelWolverines -ErrorAction SilentlyContinue)) {
    Write-Host 'Close SteelWolverines before migrating the save.' -ForegroundColor Yellow
    exit 1
}
if (-not (Test-Path -LiteralPath $SavePath)) {
    Write-Host 'No campaign save found; save migration skipped.'
    exit 0
}
if ([string]::IsNullOrWhiteSpace($BackupDir)) {
    $BackupDir = Join-Path $PSScriptRoot 'backups'
}
if (-not (Test-Path -LiteralPath $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
Copy-Item -LiteralPath $SavePath -Destination (Join-Path $BackupDir 'campaign_save.json.before_nato_integration') -Force

$leos = @('leopard_2a6m_c2', 'leopard_2a8_can')
$support = @(
    'jltv_81mm_sp_mortar', 'lav_ams_120mm', 'm142_himars', 'saab_jas_39_gripen_e', 'ifpc_enduring_shield',
    'isr_quadrotor_drone', 'pbas_fpv_drone', 'phoenix_asm_drone', 'sabre_loitering_munition',
    'm41d_120_mod', 'm109a5_155mm', 'ltv_m142_himars', 'ah64e', 'fpv_pbas', 'warmate_loitering'
)

$d = Get-Content -LiteralPath $SavePath -Raw -Encoding UTF8 | ConvertFrom-Json
$r = $d.roster
$moved = 0
if ($null -ne $r -and $null -ne $r.platoon_tanks) {
    $tanks = @($r.platoon_tanks)
    $slots = @($r.additional_slots)
    if ($tanks.Count -gt 0) {
        $remaining = @()
        foreach ($s in $slots) {
            $v = [string]$s.vehicle
            if ($leos -contains $v) {
                $ti = -1
                for ($i = 0; $i -lt $tanks.Count; $i++) {
                    if ([string]$tanks[$i] -eq '') { $ti = $i; break }
                }
                if ($ti -ge 0) {
                    $tanks[$ti] = $v
                    $vals = @{
                        platoon_upgrades = [string]$s.upgrade
                        tank_paid = [int]($s.vehicle_paid)
                        tank_kit_paid = [int]($s.upgrade_paid)
                        tank_ready_in = [int]($s.ready_in)
                        tank_ready_reason = ''
                        wingman_missions = [int]($s.vehicle_missions)
                    }
                    foreach ($key in $vals.Keys) {
                        $arr = @()
                        if ($r.PSObject.Properties.Name -contains $key) { $arr = @($r.$key) }
                        $default = 0
                        if ($key -eq 'platoon_upgrades' -or $key -eq 'tank_ready_reason') { $default = '' }
                        while ($arr.Count -lt $tanks.Count) { $arr += $default }
                        $arr[$ti] = $vals[$key]
                        if ($r.PSObject.Properties.Name -contains $key) { $r.$key = $arr }
                        else { $r | Add-Member -NotePropertyName $key -NotePropertyValue $arr -Force }
                    }
                    $moved++
                    continue
                }
            }
            $remaining += $s
        }
        $r.platoon_tanks = @($tanks)
        $r.additional_slots = @($remaining)
        if ($r.PSObject.Properties.Name -contains 'deploy_benched_attachments') {
            $r.deploy_benched_attachments = @($r.deploy_benched_attachments | Where-Object {
                -not ($_ -is [pscustomobject] -and ($leos -contains [string]$_.vehicle))
            })
        }
    }
}

$unlocked = @()
if ($d.PSObject.Properties.Name -contains 'artillery_unlocked') { $unlocked = @($d.artillery_unlocked) }
$added = 0
foreach ($s in $support) {
    if ($unlocked -notcontains $s) { $unlocked += $s; $added++ }
}
if ($d.PSObject.Properties.Name -contains 'artillery_unlocked') { $d.artillery_unlocked = @($unlocked) }
else { $d | Add-Member -NotePropertyName artillery_unlocked -NotePropertyValue @($unlocked) -Force }

if ($moved -eq 0 -and $added -eq 0) {
    Write-Host 'Save already migrated; no changes.'
    exit 0
}
$json = $d | ConvertTo-Json -Depth 100
[System.IO.File]::WriteAllText($SavePath, $json, (New-Object System.Text.UTF8Encoding($false)))
Write-Host ("Save migrated: {0} Leopard(s) -> tank slots; support IDs added: {1}" -f $moved, $added)
