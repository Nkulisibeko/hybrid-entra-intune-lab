$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

& "$ScriptDir\New-DepartmentUsers.ps1"
& "$ScriptDir\New-DepartmentShares.ps1"
& "$ScriptDir\Set-HelpdeskDelegation.ps1"
& "$ScriptDir\New-BaselineGPOs.ps1"

Write-Host "`nRunning Active Directory & DNS Health Diagnostics..." -ForegroundColor Cyan
dcdiag /q
repadmin /replsummary
Write-Host "All server configurations complete." -ForegroundColor Green
