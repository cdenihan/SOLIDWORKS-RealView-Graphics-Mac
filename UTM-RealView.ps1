# UTM 5.0.9 / SOLIDWORKS RealView - experimental registry workaround
# Windows PowerShell 5.1. Default is read-only; use -Apply to write.
[CmdletBinding()]
param([switch]$Apply)

& (Join-Path $PSScriptRoot 'RealView-Core.ps1') -Platform UTM -Apply:$Apply
