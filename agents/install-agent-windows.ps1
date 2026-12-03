# ติดตั้ง Wazuh agent บน Windows — standalone, copy ไปเครื่องลูกค้าได้เลย
# usage (PowerShell Run as Administrator):
#   .\install-agent-windows.ps1 -Manager <ip/dns> -Group cust-abc -Name abc-bkk-pc01 -Version 4.14.1
#Requires -RunAsAdministrator
param(
  [Parameter(Mandatory)] [string]$Manager,
  [Parameter(Mandatory)] [string]$Group,
  [Parameter(Mandatory)] [string]$Version,   # = เวอร์ชันของ manager (agent ห้ามใหม่กว่า)
  [string]$Name = $env:COMPUTERNAME
)
$ErrorActionPreference = 'Stop'

foreach ($p in 1514, 1515) {
  if (-not (Test-NetConnection $Manager -Port $p -WarningAction SilentlyContinue).TcpTestSucceeded) {
    throw "ต่อ ${Manager}:$p ไม่ได้ — เช็ก firewall/VPN"
  }
}
Write-Host "[OK] ต่อ ${Manager}:1514/1515 ได้"

$sec  = Read-Host "enrollment password" -AsSecureString
$pass = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))

$msi = Join-Path $env:TEMP "wazuh-agent-$Version.msi"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Invoke-WebRequest "https://packages.wazuh.com/4.x/windows/wazuh-agent-$Version-1.msi" -OutFile $msi -UseBasicParsing

$msiArgs = "/i `"$msi`" /q WAZUH_MANAGER=$Manager WAZUH_REGISTRATION_PASSWORD=$pass WAZUH_AGENT_GROUP=$Group WAZUH_AGENT_NAME=$Name"
$proc = Start-Process msiexec.exe -ArgumentList $msiArgs -Wait -PassThru
Remove-Variable pass, msiArgs
if ($proc.ExitCode -ne 0) { throw "msiexec exit code $($proc.ExitCode)" }

Start-Service WazuhSvc
Start-Sleep 10
$log = "${env:ProgramFiles(x86)}\ossec-agent\ossec.log"
if (Select-String -Path $log -Pattern "Connected to the server" -Quiet) {
  Write-Host "[OK] agent $Name ต่อ manager แล้ว"
} else {
  Write-Warning "ยังไม่เห็น 'Connected' — ดู log: $log"
}
