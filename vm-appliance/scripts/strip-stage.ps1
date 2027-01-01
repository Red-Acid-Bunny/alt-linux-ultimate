# strip-stage.ps1 — вырезание лишнего из Win10 LTSC (VM-прибор VPN).
# Идемпотентен: можно запускать повторно. Каждое действие в try/catch, лог в %TEMP%.
# Требует админа (SSH-сессия vmadmin — полный токен).
#
# ЖЁЛТЫЕ ЛИНИИ (НЕ трогать): Edge (SSO!), sshd, .NET Framework, способность к обновлениям.
# Defender удаляется ТОЛЬКО с ключом -IncludeDefender (осознанное решение владельца).

#Requires -RunAsAdministrator
param([switch]$IncludeDefender)

$Log = "$env:TEMP\strip-stage.log"
function L($m) { $line = "$(Get-Date -Format s)  $m"; Write-Host $line; Add-Content -Path $Log -Value $line }

L "=== strip-stage начат ==="

# --- 1. Службы -> Disabled
$services = 'SysMain','WSearch','DiagTrack','dmwappushservice','MapsBroker','Fax',
            'Spooler','RemoteRegistry','WerSvc','RetailDemo','WalletService',
            'WMPNetworkSvc','PhoneSvc','SCardSvr','SCPolicySvc','TapiSrv'
foreach ($s in $services) {
  try {
    Stop-Service $s -Force -ErrorAction SilentlyContinue
    Set-Service $s -StartupType Disabled -ErrorAction Stop
    L "служба disabled: $s"
  } catch { L "служба skip ($($_.Exception.Message)): $s" }
}

# --- 2. Планировщик: телеметрия и отчёты
$tasks = '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
         '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
         '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
         '\Microsoft\Windows\Autochk\Proxy',
         '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
         '\Microsoft\Windows\Windows Error Reporting\QueueReporting'
foreach ($t in $tasks) {
  try { schtasks.exe /Change /TN $t /Disable 2>$null; L "задача disabled: $t" }
  catch { L "задача skip: $t" }
}

# --- 3. Реестр: телеметрия / NCSI / прокси-автоопределение
$regs = @(
  @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection','AllowTelemetry',0),
  @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection','AllowTelemetry',0),
  @('HKLM:\SYSTEM\CurrentControlSet\Services\NlaSvc\Parameters\Internet','EnableActiveProbing',0),
  @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\NetworkConnectivityStatusIndicator','NoActiveProbe',1)
)
foreach ($r in $regs) {
  try {
    if (-not (Test-Path $r[0])) { New-Item -Path $r[0] -Force | Out-Null }
    New-ItemProperty -Path $r[0] -Name $r[1] -Value $r[2] -PropertyType DWord -Force | Out-Null
    L "reg: $($r[0]) -> $($r[1])=$($r[2])"
  } catch { L "reg skip ($($_.Exception.Message)): $($r[1])" }
}

# --- 4. Питание / память
try { powercfg /hibernate off; L "гибернация off" } catch { L "гибернация skip" }
try { Disable-MMAgent -MemoryCompression -ErrorAction Stop; L "memory compression off" }
catch { L "memory compression skip" }

# --- 5. Pagefile фиксированный 512 МБ (снижает своп-хаос в тесной аллокации)
try {
  $cs = Get-CimInstance Win32_ComputerSystem
  if ($cs.AutomaticManagedPagefile) {
    Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false }
  }
  $pf = Get-CimInstance Win32_PageFileSetting
  Set-CimInstance -InputObject $pf -Property @{ InitialSize = 512; MaximumSize = 512 }
  L "pagefile: фиксированный 512 МБ"
} catch { L "pagefile skip ($($_.Exception.Message))" }

# --- 6. CompactOS: сжатие бинарников (экономия диска, лёгкий рост CPU на чтении)
try { compact.exe /compactos:always | Out-Null; L "CompactOS on" } catch { L "CompactOS skip" }

# --- 7. Defender — ТОЛЬКО с -IncludeDefender
if ($IncludeDefender) {
  foreach ($s in 'WinDefend','WdNisSvc','Sense','SecurityHealthService') {
    try { Set-Service $s -StartupType Disabled -ErrorAction SilentlyContinue; L "Defender disabled: $s" } catch {}
  }
  try { Set-MpPreference -DisableRealtimeMonitoring $true -ErrorAction SilentlyContinue } catch {}
} else {
  L "Defender ОСТАВЛЕН (ключ -IncludeDefender не передан)"
}

L "=== ГОТОВО. ОБЯЗАТЕЛЬНА перезагрузка: shutdown /r /t 5 ==="
L "После перезагрузки: measure.ps1 + переподключение VPN (проверка posture)"
