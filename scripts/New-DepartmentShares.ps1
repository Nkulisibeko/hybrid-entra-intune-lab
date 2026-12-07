
Import-Module ActiveDirectory

$RootOU = "OU=NovaGuard_Staff,$((Get-ADDomain).DistinguishedName)"
$ShareRoot = "C:\Shares"
New-Item -Path $ShareRoot -ItemType Directory -Force | Out-Null

$Departments = @("IT", "Finance", "Sales", "HR")

foreach ($Dept in $Departments) {
    $DeptOU = "OU=$Dept,$RootOU"
    $GlobalGroup = "GRP-$Dept-Users"
    $DomainLocalGroup = "DL-Share-$Dept-Modify"

    # 1. Create Domain Local Permission Group
    if (-not (Get-ADGroup -Filter "Name -eq '$DomainLocalGroup'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $DomainLocalGroup -SamAccountName $DomainLocalGroup -GroupCategory Security -GroupScope DomainLocal -Path $DeptOU
    }

    # 2. Nest Global Group inside Domain Local Group (AGDLP)
    Add-ADGroupMember -Identity $DomainLocalGroup -Members $GlobalGroup -ErrorAction SilentlyContinue

    # 3. Create Department Folder and SMB Share
    $FolderPath = "$ShareRoot\$Dept"
    New-Item -Path $FolderPath -ItemType Directory -Force | Out-Null
    if (-not (Get-SmbShare -Name $Dept -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $Dept -Path $FolderPath -FullAccess "Authenticated Users"
    }

    # 4. Disable Inheritance and Apply Strict NTFS ACLs
    $Acl = Get-Acl $FolderPath
    $Acl.SetAccessRuleProtection($true, $false) # Disable inheritance, remove inherited rules

    $AdminRule  = New-Object System.Security.AccessControl.FileSystemAccessRule("BUILTIN\Administrators", "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")
    $SystemRule = New-Object System.Security.AccessControl.FileSystemAccessRule("NT AUTHORITY\SYSTEM", "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")
    $DeptRule   = New-Object System.Security.AccessControl.FileSystemAccessRule("NOVAGUARD\$DomainLocalGroup", "Modify", "ContainerInherit,ObjectInherit", "None", "Allow")

    $Acl.AddAccessRule($AdminRule)
    $Acl.AddAccessRule($SystemRule)
    $Acl.AddAccessRule($DeptRule)
    Set-Acl -Path $FolderPath -AclObject $Acl
}

Write-Host "AGDLP Domain Local groups, SMB shares, and NTFS permissions configured." -ForegroundColor Green
