param(
    [int]$InactiveDays = 60,
    [string]$OutputDir = "$PSScriptRoot\Reports"
)

Import-Module ActiveDirectory

if (-not (Test-Path $OutputDir)) {
    New-Item -Path $OutputDir -ItemType Directory -Force | Out-Null
}

$Timestamp = Get-Date -Format "yyyyMMdd_HHmm"
$ReportPath = "$OutputDir\AD_Security_Audit_$Timestamp.csv"
$CutoffDate = (Get-Date).AddDays(-$InactiveDays)
$Findings = @()

# 1. Check for PasswordNeverExpires on enabled accounts
Get-ADUser -Filter {Enabled -eq $true -and PasswordNeverExpires -eq $true} -Properties PasswordNeverExpires, Department | ForEach-Object {
    $Findings += [PSCustomObject]@{
        Category       = "PasswordNeverExpires"
        Severity       = "High"
        SamAccountName = $_.SamAccountName
        Name           = $_.Name
        Department     = $_.Department
        Details        = "Enabled account exempt from 90-day password rotation"
    }
}

# 2. Check for stale accounts inactive for 60+ days
Get-ADUser -Filter {Enabled -eq $true} -Properties LastLogonDate, Department | Where-Object {
    $_.LastLogonDate -ne $null -and $_.LastLogonDate -lt $CutoffDate
} | ForEach-Object {
    $Findings += [PSCustomObject]@{
        Category       = "InactiveAccount"
        Severity       = "Medium"
        SamAccountName = $_.SamAccountName
        Name           = $_.Name
        Department     = $_.Department
        Details        = "Last logon: $($_.LastLogonDate.ToString('yyyy-MM-dd'))"
    }
}

# 3. Check for currently locked-out accounts
Search-ADAccount -LockedOut -UsersOnly | ForEach-Object {
    $Findings += [PSCustomObject]@{
        Category       = "LockedOutAccount"
        Severity       = "Low"
        SamAccountName = $_.SamAccountName
        Name           = $_.Name
        Department     = "N/A"
        Details        = "Account locked due to invalid logon attempts"
    }
}

# 4. Audit privileged group memberships
$PrivilegedGroups = @("Domain Admins", "Enterprise Admins", "Schema Admins")
foreach ($Group in $PrivilegedGroups) {
    Get-ADGroupMember -Identity $Group -ErrorAction SilentlyContinue | ForEach-Object {
        $Findings += [PSCustomObject]@{
            Category       = "PrivilegedGroupMember"
            Severity       = "Critical"
            SamAccountName = $_.SamAccountName
            Name           = $_.Name
            Department     = "Privileged"
            Details        = "Direct member of $Group"
        }
    }
}

$Findings | Export-Csv -Path $ReportPath -NoTypeInformation
$Findings | Format-Table -AutoSize
Write-Host "Security audit complete. $($Findings.Count) findings exported to: $ReportPath" -ForegroundColor Green
