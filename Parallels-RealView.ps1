# SolidWorks RealView Graphics Registry Fix for Parallels (Cross-Version)

$swKey = "HKCU:\Software\SolidWorks"
$allowListPath = "$swKey\AllowList"
$currentPath = "$allowListPath\Current"

# 1. Verify SolidWorks is present
if (-not (Test-Path $swKey)) {
    Write-Host "Error: SolidWorks registry key not found. Is SolidWorks installed on this Windows VM?" -ForegroundColor Red
    exit
}

# 2. Safely retrieve the dynamic Renderer and Vendor strings
try {
    $renderer = (Get-ItemProperty -Path $currentPath -Name "renderer" -ErrorAction Stop).renderer
    $vendor   = (Get-ItemProperty -Path $currentPath -Name "vendor" -ErrorAction Stop).vendor
} catch {
    Write-Host "Error: Could not detect the 'renderer' or 'vendor' hardware strings." -ForegroundColor Red
    Write-Host "Fix: Please open SolidWorks, create a new Part file, and then completely close SolidWorks. Run this script again." -ForegroundColor Yellow
    exit
}

Write-Host "Detected Renderer: $renderer" -ForegroundColor Cyan
Write-Host "Detected Vendor:   $vendor" -ForegroundColor Cyan

# 3. Apply the Shader Workaround
$shaderKeyPath = "$allowListPath\Gl2Shaders\Other\$renderer"
if (-not (Test-Path $shaderKeyPath)) {
    # Force creates the path even if Gl2Shaders\Other doesn't exist yet
    New-Item -Path $shaderKeyPath -Force | Out-Null 
}
New-ItemProperty -Path $shaderKeyPath -Name "Workarounds" -PropertyType DWord -Value 0x04000480 -Force | Out-Null
Write-Host "Applied Renderer Shader fix." -ForegroundColor Green

# 4. Apply the Vendor Workaround
$vendorKeyPath = "$allowListPath\$vendor"
if (-not (Test-Path $vendorKeyPath)) {
    New-Item -Path $vendorKeyPath -Force | Out-Null
}
New-ItemProperty -Path $vendorKeyPath -Name "Workarounds" -PropertyType DWord -Value 0x04000480 -Force | Out-Null
Write-Host "Applied Vendor fix." -ForegroundColor Green

Write-Host "`nAll registry changes applied successfully! You can now launch SolidWorks and enable RealView Graphics." -ForegroundColor Green
