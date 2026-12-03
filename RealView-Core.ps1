# Shared SOLIDWORKS RealView diagnostics and registry workaround
# Windows PowerShell 5.1. Default is read-only; use -Apply to write.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('UTM', 'Parallels')]
    [string]$Platform,
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
$base = 'Software\SolidWorks\AllowList'
$current = "HKCU:\$base\Current"
$mask = 0x04000480

$running = @(Get-Process -Name SLDWORKS -ErrorAction SilentlyContinue)
if ($running.Count -gt 0) {
    if ($Apply) {
        throw "SOLIDWORKS is running (PID: $($running.Id -join ', ')). Save your work and close it before applying."
    }
    Write-Warning 'SOLIDWORKS is running. Read-only diagnostics will continue.'
}

$gpus = @(Get-CimInstance Win32_VideoController)
$gpus | Select-Object Name, DriverVersion, Status | Format-Table -AutoSize | Out-Host
$gpuPattern = if ($Platform -eq 'UTM') { 'VirtIO.*GPU.*3D' } else { '\bParallels\b' }
$gpu = @($gpus | Where-Object { $_.Name -match $gpuPattern -and $_.Status -eq 'OK' })

# Mapping layers are informational only for Parallels.
try {
    $packs = @(Get-AppxPackage | Where-Object { $_.Name -match 'D3DMappingLayers' })
    $packs | Select-Object Name, Version, Architecture | Format-Table -AutoSize | Out-Host
} catch {
    if ($Platform -eq 'UTM') { throw }
    Write-Warning "Could not query D3D mapping layers: $_"
}
if (-not (Test-Path -LiteralPath $current)) {
    throw 'No current SOLIDWORKS graphics record. Open a part in SOLIDWORKS and retry.'
}
$info = Get-ItemProperty -LiteralPath $current
$renderer = [string]$info.Renderer
$vendor = [string]$info.Vendor
Write-Host "Renderer: $renderer"
Write-Host "Vendor:   $vendor"
Write-Host ('Current Workarounds: {0}' -f $info.Workarounds)

# Fail closed on unrecognized or stale graphics identifiers when applying.
if ($Platform -eq 'UTM') {
    $expected = ($gpu.Count -gt 0 -and $renderer -eq 'D3D12 (Red Hat VirtIO GPU 3D controller)' -and $vendor -eq 'Microsoft Corporation')
    $mismatchWarning = 'The detected graphics stack does not match the verified UTM identifiers.'
} else {
    # Keep the renderer and vendor dynamic because Parallels identifiers vary by Mac.
    $validNames = (-not [string]::IsNullOrWhiteSpace($renderer) -and
        -not [string]::IsNullOrWhiteSpace($vendor) -and
        $renderer -notmatch '[\\\x00]' -and $vendor -notmatch '[\\\x00]' -and
        $vendor -notin @('Current', 'Gl2Shaders'))
    $parallelsRecord = ($renderer -match '\bParallels\b' -or $vendor -match '\bParallels\b')
    $softwareRenderer = ($renderer -match 'GDI Generic|Microsoft Basic Render|llvmpipe|SwiftShader|Software Rasterizer')
    $expected = ($gpu.Count -gt 0 -and $validNames -and $parallelsRecord -and -not $softwareRenderer)
    $mismatchWarning = 'The detected graphics stack does not match the expected Parallels identifiers.'
}
if (-not $expected) {
    Write-Warning $mismatchWarning
    if ($Apply) { throw 'No changes made. Review the detected graphics identifiers first.' }
    if ($Platform -eq 'Parallels') {
        Write-Host 'Diagnostics complete. No registry changes made.' -ForegroundColor Green
    }
    return
}

$targets = @("$base\Gl2Shaders\Other\$renderer", "$base\$vendor")
$root = [Microsoft.Win32.Registry]::CurrentUser
$before = @()
foreach ($target in $targets) {
    $key = $root.OpenSubKey($target)
    $exists = $null -ne $key
    $hasValue = $false
    $value = $null
    $kind = $null
    if ($exists) {
        try {
            $hasValue = $key.GetValueNames() -contains 'Workarounds'
            if ($hasValue) {
                $value = $key.GetValue('Workarounds', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                $kind = $key.GetValueKind('Workarounds')
            }
        } finally { $key.Dispose() }
    }
    $before += [pscustomobject]@{ Path=$target; KeyExisted=$exists; ValueExisted=$hasValue; Value=$value; Kind=$kind }
    Write-Host "HKCU\$target"
    Write-Host "  Previous: $value; Proposed: 0x04000480"
}
if (-not $Apply) {
    Write-Host 'Diagnostics complete. No registry changes made.' -ForegroundColor Green
    return
}

$backupDir = Join-Path $env:USERPROFILE 'RealView-Backups'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$backup = Join-Path $backupDir ('AllowList-{0}.reg' -f (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
& reg.exe export "HKCU\$base" $backup /y
if ($LASTEXITCODE -ne 0) { throw 'Registry export failed. No changes made.' }
Write-Host "Backup: $backup"

$attempted = @()
try {
    foreach ($entry in $before) {
        $attempted += $entry
        $key = $root.CreateSubKey($entry.Path)
        try {
            $key.SetValue('Workarounds', [int]$mask, [Microsoft.Win32.RegistryValueKind]::DWord)
            if ($key.GetValue('Workarounds') -ne $mask -or $key.GetValueKind('Workarounds') -ne [Microsoft.Win32.RegistryValueKind]::DWord) {
                throw "Verification failed for $($entry.Path)"
            }
        } finally { $key.Dispose() }
        Write-Host "Patched: HKCU\$($entry.Path)" -ForegroundColor Green
    }
} catch {
    $failure = $_
    foreach ($entry in $attempted) {
        try {
            $key = $root.OpenSubKey($entry.Path, $true)
            if ($null -ne $key) {
                try {
                    if ($entry.ValueExisted) { $key.SetValue('Workarounds', $entry.Value, $entry.Kind) }
                    else { $key.DeleteValue('Workarounds', $false) }
                    $empty = ($key.ValueCount -eq 0 -and $key.SubKeyCount -eq 0)
                } finally { $key.Dispose() }
                if (-not $entry.KeyExisted -and $empty) { $root.DeleteSubKey($entry.Path, $false) }
            }
        } catch { Write-Warning "Automatic rollback failed for $($entry.Path): $_" }
    }
    throw $failure
}
Write-Host 'Registry writes verified. RealView rendering is not yet verified.' -ForegroundColor Green
Write-Host 'Restart SOLIDWORKS, open a part, and test RealView.'
