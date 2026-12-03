# Parallels Desktop / SOLIDWORKS RealView - experimental registry workaround
# Windows PowerShell 5.1. Default is read-only; use -Apply to write.
[CmdletBinding()]
param([switch]$Apply)

& (Join-Path $PSScriptRoot 'RealView-Core.ps1') -Platform Parallels -Apply:$Apply
