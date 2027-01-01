# measure.ps1 — замер RAM гостя: строка сводки + топ процессов.
# На хосте для сверки: virsh dommemstat vpn-win

$os = Get-CimInstance Win32_OperatingSystem
$totalMB = [math]::Round($os.TotalVisibleMemorySize / 1KB)
$freeMB  = [math]::Round($os.FreePhysicalMemory / 1KB)
$usedMB  = $totalMB - $freeMB
Write-Host ("RAM: used {0} MB / total {1} MB (free {2} MB)" -f $usedMB, $totalMB, $freeMB)
Write-Host "--- Топ процессов по WS ---"
Get-Process |
  Sort-Object WS -Descending |
  Select-Object -First 12 @{ n = 'MB'; e = { [math]::Round($_.WS / 1MB) } }, Name |
  Format-Table -AutoSize
