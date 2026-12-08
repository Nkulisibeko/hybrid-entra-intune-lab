# Hybrid Identity & Device Management Lab (Windows Server 2025 + Entra ID + Intune)

An end-to-end enterprise hybrid identity, governance, and endpoint management lab simulating a corporate IT infrastructure (**NovaGuard Technologies**). Built to demonstrate Infrastructure-as-Code (IaC) automation with PowerShell, Active Directory hardening, hybrid identity synchronization, and cloud device management across on-premises and Azure endpoints.

---

## 1. Lab Architecture & Network Design

| Component | Hostname / Resource | Role & Configuration | Network / IP Details |
| :--- | :--- | :--- | :--- |
| **Hyper-V Host** | `LAPTOP-1KI99FQO` | Windows 11 Pro Host running Hyper-V Internal Switch (`NovaGuard Technologies`) + NAT (`NovaGuardNAT`) | `192.168.10.1/24` (NAT Gateway) |
| **Domain Controller** | `DC01.NovaGuard.Tech` | Windows Server 2025 Standard (AD DS, DNS, SMB File Server, Group Policy, Entra Connect Sync) | Static IP: `192.168.10.10/24`<br>Gateway: `192.168.10.1`<br>DNS: `192.168.10.10` (Forwarders: `8.8.8.8`, `1.1.1.1`) |
| **Cloud Identity Plane** | Microsoft Entra ID | Hybrid identity tenant (`nkululekosibeko13outlook.onmicrosoft.com`) synced via Microsoft Entra Connect Sync | Outbound HTTPS (TCP 443) |
| **On-Prem Endpoint VM** | `WIN11-LAB01` | Hyper-V Windows 11 client (`OS 10.0.26300.9457`) enrolled in Microsoft Intune (`Corporate` ownership) | Hyper-V Internal Switch (`192.168.10.0/24`) |
| **Cloud Endpoint VM** | `WIN11-CLIENT01` | Azure Windows 11 Pro 25H2 Gen2 VM (`Standard_D2ns_v6`, 2 vCPUs, 8 GiB RAM, Trusted Launch) in `RG-NovaHuard-Lab`, Entra-joined & Intune-enrolled | Azure VNet (`172.16.0.4`) + NSG (`WIN11-CLIENT01-nsg`, RDP TCP 3389 restricted to Admin IP) |

---

## 2. Repository Structure

- `README.md` — Architecture overview, governance model, and troubleshooting runbook
- `data/new_hires.csv` — Sample HR onboarding and offboarding feed for bulk identity provisioning
- `scripts/New-DepartmentUsers.ps1` — Creates departmental OUs, Global security groups, and 15 staff accounts
- `scripts/New-DepartmentShares.ps1` — Implements AGDLP Domain Local groups, SMB shares, and NTFS ACLs
- `scripts/Set-HelpdeskDelegation.ps1` — Delegates least-privilege password-reset and account-unlock rights to IT
- `scripts/New-BaselineGPOs.ps1` — Configures domain password policy, Workstations OU, and MDM auto-enroll GPO
- `scripts/Invoke-ServerSetup.ps1` — Idempotent master orchestrator running all server build scripts sequentially
- `scripts/Import-BulkADUsers.ps1` — Bulk CSV onboarding and offboarding automation with timestamped CSV audit reporting
- `scripts/Get-ADSecurityAudit.ps1` — Scans for non-expiring passwords, stale accounts, lockouts, and privileged group memberships
- `scripts/Invoke-ADHygiene.ps1` — Automated dormant-account remediation with `-WhatIf` dry-run support
- `scripts/Sync-And-ManageEntra.ps1` — Triggers Entra Connect delta sync and manages cloud security groups via Microsoft Graph API

---

## 3. Security & Governance Implementation

- **Idempotent PowerShell Automation:** Every provisioning script checks existing state (`Get-ADOrganizationalUnit`, `Get-ADGroup`, `Get-ADUser`, `Get-GPO`) before creating objects, preventing duplicate-object errors on re-runs.
- **AGDLP Access Control Model:** Accounts (15 departmental staff) are nested into Global Groups (`GRP-<Dept>-Users`), which are nested into Domain Local Groups (`DL-Share-<Dept>-Modify`), which receive `Modify` NTFS permissions with inheritance disabled on `C:\Shares\<Dept>`.
- **Principle of Least Privilege (Helpdesk Delegation & Enrollment):** Delegated `Reset Password`, `pwdLastSet`, and `lockoutTime` permissions on `OU=NovaGuard_Staff` exclusively to `GRP-IT-Users` so technicians do not operate as Domain Admins. Azure endpoint onboarding uses a local break-glass account (`localadmin`) for initial provisioning followed by standard licensed user enrollment (`test.user`) rather than a Global Administrator account.
- **Automated Security Auditing & Lifecycle Hygiene:** `Get-ADSecurityAudit.ps1` exports compliance findings (`PasswordNeverExpires`, 60+ day inactive accounts, lockouts, and privileged group membership) to CSV, while `Invoke-ADHygiene.ps1` enforces 90-day dormant account remediation using `SupportsShouldProcess` (`-WhatIf`).
- **Baseline Group Policy Objects (GPOs):**
  - **Default Domain Policy:** Enforces 12-character minimum password length, 90-day maximum age, and account lockout after 5 failed attempts (15-minute lockout window).
  - **GPO-Workstation-Baseline (linked to `OU=NovaGuard_Workstations`):** Enables automatic Intune MDM enrollment (`AutoEnrollMDM = 1`) and synchronous foreground network logon (`SyncForegroundPolicy = 1`).
- **Azure FinOps, Tagging & Network Hardening (`WIN11-CLIENT01`):**
  - Applied enterprise governance tags (`Environment=Lab`, `Owner=admin.nsibeko@novaguard.tech`, `Project=NovaGuard-Endpoint-Lab`, `CostCenter=IT-Infra-Sec`, `ManagedBy=Intune`) across all deployed Azure resources.
  - Configured `22:00 UTC+02:00` auto-shutdown alongside manual VM deallocation (`Stopped (deallocated)`) to eliminate idle compute burn.
  - Restricted inbound NSG TCP `3389` source rules strictly to the administrator's public IP address (`My IP address`).
- **Intune Endpoint Compliance (`NovaGuard-Win11-Baseline`):**
  - Enforces BitLocker disk encryption, Secure Boot, Code Integrity, Windows Defender Firewall, and Microsoft Defender Antimalware real-time protection across corporate Windows endpoints.
  - Verified **2/2 Corporate Windows devices** (`WIN11-LAB01` and `WIN11-CLIENT01`) enrolled under `test.user` and reporting **Compliant** status in Microsoft Intune.

---

## 4. Diagnostic & Troubleshooting Runbook

| Symptom | Root Cause Isolated | Verification Command |
| :--- | :--- | :--- |
| AD DS promotion showed `169.254.x.x` APIPA address | Virtual NIC showed `Media disconnected` because it was unbound from the Hyper-V Internal switch | `ipconfig /all` (confirm `192.168.10.10` bound after attaching `NovaGuard Technologies` switch) |
| Host gateway (`192.168.10.1`) ping timed out while internet worked | Host Windows Defender Firewall blocks inbound ICMPv4 Echo Requests on `vEthernet` while NAT still routes traffic | `Test-NetConnection 8.8.8.8` (`PingSucceeded : True`) & `Resolve-DnsName login.microsoftonline.com` |
| PowerShell rejected script execution by filename alone | PowerShell blocks current-directory execution without explicit relative path prefix (`.\`) | `Set-ExecutionPolicy Bypass -Scope Process` then `.\ScriptName.ps1` |
| RDP sign-in failed when authenticating as `AzureAD\test.user` on `WIN11-CLIENT01` | CredSSP and Network Level Authentication (NLA) attempt local credential validation from a non-Entra-joined client before reaching the remote Windows lock screen | Disabled NLA on `WIN11-CLIENT01`, connected via custom `.rdp` profile (`enablecredsspsupport:i:0`, `authentication level:i:2`), and verified `dsregcmd /status` (`AzureAdJoined : YES`, `AzureAdPrt : YES`) |
