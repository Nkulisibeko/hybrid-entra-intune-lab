[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [int]$InactiveDays = 90
)

Import-Module ActiveDirectory

$DomainDN = (Get-ADDomain).DistinguishedName
$StaffOU = "OU=NovaGuard_Staff,$DomainDN"
$DisabledOU = "OU=Disabled_Users,$DomainDN"
$CutoffDate = (Get-Date).AddDays(-$InactiveDays)

if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$DisabledOU'" -ErrorAction SilentlyContinue)) {
    New-ADOrganizationalUnit -Name "Disabled_Users" -Path $DomainDN -ProtectedFromAccidentalDeletion $true
}

$StaleUsers = Get-ADUser -Filter {Enabled -eq $true} -SearchBase $StaffOU -Properties LastLogonDate, MemberOf | Where-Object {
    $_.LastLogonDate -ne $null -and $_.LastLogonDate -lt $CutoffDate
}

if ($StaleUsers.Count -eq 0) {
    Write-Host "Hygiene check complete: 0 accounts inactive for $InactiveDays+ days inside NovaGuard_Staff." -ForegroundColor Green
    return
}

foreach ($User in $StaleUsers) {
    if ($PSCmdlet.ShouldProcess($User.SamAccountName, "Disable account, strip groups, and move to Disabled_Users")) {
        Disable-ADAccount -Identity $User.SamAccountName
        foreach ($GroupDN in $User.MemberOf) {
            Remove-ADGroupMember -Identity $GroupDN -Members $User.SamAccountName -Confirm:$false
        }
        Move-ADObject -Identity $User.DistinguishedName -TargetPath $DisabledOU
        Write-Host "Remediated stale account: $($User.SamAccountName)" -ForegroundColor Yellow
    }
}
