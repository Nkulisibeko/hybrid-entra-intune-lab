Import-Module ActiveDirectory
Import-Module GroupPolicy

$Domain = Get-ADDomain
$DomainDN = $Domain.DistinguishedName
$DomainDNS = $Domain.DNSRoot

# 1. Create Workstations OU (default Computers container cannot hold GPOs)
$WorkstationsOU = "OU=NovaGuard_Workstations,$DomainDN"
if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$WorkstationsOU'" -ErrorAction SilentlyContinue)) {
    New-ADOrganizationalUnit -Name "NovaGuard_Workstations" -Path $DomainDN -ProtectedFromAccidentalDeletion $true
}

# 2. Configure Default Domain Password & Lockout Policy
Set-ADDefaultDomainPasswordPolicy -Identity $DomainDNS `
    -MinPasswordLength 12 `
    -PasswordHistoryCount 12 `
    -MaxPasswordAge (New-TimeSpan -Days 90) `
    -MinPasswordAge (New-TimeSpan -Days 1) `
    -ComplexityEnabled $true `
    -LockoutThreshold 5 `
    -LockoutDuration (New-TimeSpan -Minutes 15) `
    -LockoutObservationWindow (New-TimeSpan -Minutes 15)

# 3. Create and Link Workstation Baseline GPO
$GPOName = "GPO-Workstation-Baseline"
if (-not (Get-GPO -Name $GPOName -ErrorAction SilentlyContinue)) {
    New-GPO -Name $GPOName -Comment "Enables Hybrid Entra MDM auto-enrollment and synchronous network logon" | Out-Null
}
New-GPLink -Name $GPOName -Target $WorkstationsOU -LinkEnabled Yes -ErrorAction SilentlyContinue | Out-Null

# Enable Automatic MDM Enrollment (User Credential = 1)
Set-GPRegistryValue -Name $GPOName `
    -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\MDM" `
    -ValueName "AutoEnrollMDM" -Type DWord -Value 1 | Out-Null

Set-GPRegistryValue -Name $GPOName `
    -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\MDM" `
    -ValueName "UseAADCredentialType" -Type DWord -Value 1 | Out-Null

# Always wait for network at computer startup and logon
Set-GPRegistryValue -Name $GPOName `
    -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Winlogon" `
    -ValueName "SyncForegroundPolicy" -Type DWord -Value 1 | Out-Null

gpupdate /force | Out-Null
Write-Host "Completed: Password policy, NovaGuard_Workstations OU, and GPO-Workstation-Baseline configured." -ForegroundColor Green
