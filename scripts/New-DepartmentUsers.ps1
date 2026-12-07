Import-Module ActiveDirectory

$DomainDN = (Get-ADDomain).DistinguishedName
$UPNSuffix = "nkululekosibeko13outlook.onmicrosoft.com"
$Password = ConvertTo-SecureString "NovaGuard@2026!" -AsPlainText -Force

# 1. Create Top-Level Corporate OU and Departmental Sub-OUs
$RootOU = "OU=NovaGuard_Staff,$DomainDN"
if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$RootOU'" -ErrorAction SilentlyContinue)) {
    New-ADOrganizationalUnit -Name "NovaGuard_Staff" -Path $DomainDN -ProtectedFromAccidentalDeletion $true
}

$Departments = @("IT", "Finance", "Sales", "HR")
foreach ($Dept in $Departments) {
    $DeptPath = "OU=$Dept,$RootOU"
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$DeptPath'" -ErrorAction SilentlyContinue)) {
        New-ADOrganizationalUnit -Name $Dept -Path $RootOU -ProtectedFromAccidentalDeletion $true
    }
    $GroupName = "GRP-$Dept-Users"
    if (-not (Get-ADGroup -Filter "Name -eq '$GroupName'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $GroupName -SamAccountName $GroupName -GroupCategory Security -GroupScope Global -Path $DeptPath
    }
}

# 2. Define 15 Departmental Users
$Users = @(
    @{ First="Thabo";   Last="Mokoena";   Sam="thabo.mokoena";   Dept="IT";      Title="IT Support Technician" },
    @{ First="Lerato";  Last="Khumalo";   Sam="lerato.khumalo";  Dept="IT";      Title="Systems Administrator" },
    @{ First="Sipho";   Last="Ndlovu";    Sam="sipho.ndlovu";    Dept="IT";      Title="Network Engineer" },
    @{ First="Zanele";  Last="Dlamini";   Sam="zanele.dlamini";  Dept="IT";      Title="Security Analyst" },
    @{ First="Kabelo";  Last="Molefe";    Sam="kabelo.molefe";   Dept="Finance"; Title="Financial Accountant" },
    @{ First="Naledi";  Last="Sithole";   Sam="naledi.sithole";  Dept="Finance"; Title="Payroll Specialist" },
    @{ First="Bongani"; Last="Zwane";     Sam="bongani.zwane";   Dept="Finance"; Title="Accounts Payable Clerk" },
    @{ First="Ayanda";  Last="Mthembu";   Sam="ayanda.mthembu";  Dept="Finance"; Title="Finance Manager" },
    @{ First="Tshepo";  Last="Mahlangu";  Sam="tshepo.mahlangu"; Dept="Sales";   Title="Account Executive" },
    @{ First="Precious";Last="Nkosi";     Sam="precious.nkosi";  Dept="Sales";   Title="Sales Coordinator" },
    @{ First="Sibusiso";Last="Khumalo";   Sam="sibusiso.khumalo";Dept="Sales";   Title="Business Development Rep" },
    @{ First="Karabo";  Last="Tau";       Sam="karabo.tau";      Dept="Sales";   Title="Regional Sales Lead" },
    @{ First="Mpho";    Last="Modise";    Sam="mpho.modise";     Dept="HR";      Title="HR Business Partner" },
    @{ First="Lindiwe"; Last="Cele";      Sam="lindiwe.cele";    Dept="HR";      Title="Talent Acquisition Specialist" },
    @{ First="Jabu";    Last="Maseko";    Sam="jabu.maseko";     Dept="HR";      Title="HR Operations Officer" }
)

# 3. Create Users and Assign to Departmental Security Groups
foreach ($U in $Users) {
    $TargetOU = "OU=$($U.Dept),$RootOU"
    $UPN = "$($U.Sam)@$UPNSuffix"
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($U.Sam)'" -ErrorAction SilentlyContinue)) {
        New-ADUser `
            -Name "$($U.First) $($U.Last)" `
            -GivenName $U.First `
            -Surname $U.Last `
            -SamAccountName $U.Sam `
            -UserPrincipalName $UPN `
            -Department $U.Dept `
            -Title $U.Title `
            -Path $TargetOU `
            -AccountPassword $Password `
            -Enabled $true `
            -ChangePasswordAtLogon $false
    }
    Add-ADGroupMember -Identity "GRP-$($U.Dept)-Users" -Members $U.Sam -ErrorAction SilentlyContinue
}

Write-Host "Completed: 4 OUs, 4 Security Groups, and 15 Users created." -ForegroundColor Green
