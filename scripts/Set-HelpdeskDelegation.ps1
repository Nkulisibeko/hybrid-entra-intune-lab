Import-Module ActiveDirectory

$Domain = Get-ADDomain
$NetBIOS = $Domain.NetBIOSName
$StaffOU = "OU=NovaGuard_Staff,$($Domain.DistinguishedName)"
$ITGroup = "$NetBIOS\GRP-IT-Users"

# Delegate Reset Password, Force Change Password at Next Logon, and Unlock Account on descendant User objects
dsacls "$StaffOU" /I:S /G "${ITGroup}:CA;Reset Password;user" | Out-Null
dsacls "$StaffOU" /I:S /G "${ITGroup}:RPWP;pwdLastSet;user" | Out-Null
dsacls "$StaffOU" /I:S /G "${ITGroup}:RPWP;lockoutTime;user" | Out-Null

Write-Host "Completed: IT helpdesk password-reset and unlock delegation applied to NovaGuard_Staff." -ForegroundColor Green
