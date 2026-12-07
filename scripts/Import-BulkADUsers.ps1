param(
    [string]$CsvPath = "$PSScriptRoot\new_hires.csv",
    [string]$ReportPath = "$PSScriptRoot\AD_Bulk_Audit_$(Get-Date -Format 'yyyyMMdd_HHmm').csv"
)

Import-Module ActiveDirectory

$DomainDN = (Get-ADDomain).DistinguishedName
$RootOU = "OU=NovaGuard_Staff,$DomainDN"
$DisabledOU = "OU=Disabled_Users,$DomainDN"
$UPNSuffix = "nkululekosibeko13outlook.onmicrosoft.com"
$DefaultPassword = ConvertTo-SecureString "NovaGuard@2026!" -AsPlainText -Force

# Ensure Disabled_Users OU exists for offboarding
if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$DisabledOU'" -ErrorAction SilentlyContinue)) {
    New-ADOrganizationalUnit -Name "Disabled_Users" -Path $DomainDN -ProtectedFromAccidentalDeletion $true
}

$AuditLog = @()
$Records = Import-Csv -Path $CsvPath

foreach ($Row in $Records) {
    $Sam = $Row.SamAccountName.Trim()
    $Dept = $Row.Department.Trim()
    $Action = $Row.Action.Trim()

    try {
        if ($Action -eq "Create") {
            $TargetOU = "OU=$Dept,$RootOU"
            $UPN = "$Sam@$UPNSuffix"

            if (-not (Get-ADUser -Filter "SamAccountName -eq '$Sam'" -ErrorAction SilentlyContinue)) {
                New-ADUser `
                    -Name "$($Row.FirstName) $($Row.LastName)" `
                    -GivenName $Row.FirstName `
                    -Surname $Row.LastName `
                    -SamAccountName $Sam `
                    -UserPrincipalName $UPN `
                    -Department $Dept `
                    -Title $Row.Title `
                    -Path $TargetOU `
                    -AccountPassword $DefaultPassword `
                    -Enabled $true `
                    -ChangePasswordAtLogon $true

                Add-ADGroupMember -Identity "GRP-$Dept-Users" -Members $Sam
                $Status = "Created and added to GRP-$Dept-Users"
            } else {
                $Status = "Skipped - Account already exists"
            }
        }
        elseif ($Action -eq "Disable") {
            $UserObj = Get-ADUser -Identity $Sam -Properties MemberOf
            Disable-ADAccount -Identity $Sam

            # Strip all non-primary security groups on offboarding
            foreach ($GroupDN in $UserObj.MemberOf) {
                Remove-ADGroupMember -Identity $GroupDN -Members $Sam -Confirm:$false
            }

            Move-ADObject -Identity $UserObj.DistinguishedName -TargetPath $DisabledOU
            $Status = "Disabled, groups stripped, moved to Disabled_Users"
        }
    }
    catch {
        $Status = "Error: $($_.Exception.Message)"
    }

    $AuditLog += [PSCustomObject]@{
        Timestamp      = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
        SamAccountName = $Sam
        Department     = $Dept
        Action         = $Action
        Result         = $Status
    }
}

$AuditLog | Export-Csv -Path $ReportPath -NoTypeInformation
$AuditLog | Format-Table -AutoSize
Write-Host "Audit log exported to: $ReportPath" -ForegroundColor Green
