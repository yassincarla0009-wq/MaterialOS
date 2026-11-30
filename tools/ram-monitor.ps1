# Logs RAM usage every 15 seconds while Material OS builds.
# Windows total/free, the WSL VM's memory (vmmem), and what's used inside Ubuntu.
param([string]$Log = "E:\Projects\MaterialOS\logs\ram.log", [int]$Seconds = 15)

New-Item -ItemType Directory -Force (Split-Path $Log) | Out-Null
"time,win_used_gb,win_free_gb,wsl_vm_gb,wsl_used_mb,wsl_total_mb,top_process" | Out-File $Log -Encoding utf8
while ($true) {
    $os = Get-CimInstance Win32_OperatingSystem
    $total = $os.TotalVisibleMemorySize / 1MB
    $free = $os.FreePhysicalMemory / 1MB
    $vm = (Get-Process vmmem, vmmemWSL -ErrorAction SilentlyContinue | Measure-Object WorkingSet64 -Sum).Sum / 1GB
    $inside = (wsl -u root -- sh -c "free -m | awk '/Mem:/ {print `$3\",\"`$2}'" 2>$null)
    $top = (wsl -u root -- sh -c "ps -eo rss,comm --sort=-rss | sed -n 2p" 2>$null) -replace '\s+', ' '
    "{0},{1:N1},{2:N1},{3:N1},{4},{5}" -f (Get-Date -Format "HH:mm:ss"), ($total - $free), $free, $vm, $inside, $top.Trim() | Out-File $Log -Append -Encoding utf8
    Start-Sleep $Seconds
}
