# Writes the Material OS ISO to a USB stick (raw, like Rufus "DD mode"), then verifies it.
# Needs admin. Refuses anything that is not a removable USB disk.
#   powershell -ExecutionPolicy Bypass -File flash-usb.ps1 -DiskNumber 1 -ExpectedSizeBytes <bytes> -Iso <path> -Log <path>
param(
    [Parameter(Mandatory)][int]$DiskNumber,
    [Parameter(Mandatory)][long]$ExpectedSizeBytes,
    [Parameter(Mandatory)][string]$Iso,
    [Parameter(Mandatory)][string]$Log
)
$ErrorActionPreference = 'Stop'
function Say($m) { $line = '{0}  {1}' -f (Get-Date -Format 'HH:mm:ss'), $m; Add-Content -Path $Log -Value $line; Write-Host $line }

try {
    Set-Content -Path $Log -Value ''
    # --- safety checks: must be the exact USB disk we were told about
    $disk = Get-Disk -Number $DiskNumber
    if ($disk.BusType -ne 'USB') { throw "disk $DiskNumber is $($disk.BusType), not USB - refusing" }
    if ($disk.IsBoot -or $disk.IsSystem) { throw "disk $DiskNumber is a boot/system disk - refusing" }
    if ($disk.Size -ne $ExpectedSizeBytes) { throw "disk $DiskNumber size changed ($($disk.Size) != $ExpectedSizeBytes) - was the stick swapped? refusing" }
    if ($disk.Size -gt 256GB) { throw "disk $DiskNumber is bigger than 256 GB - doesn't look like a USB stick, refusing" }
    $isoLen = (Get-Item $Iso).Length
    if ($isoLen -gt $disk.Size) { throw "ISO is bigger than the stick" }
    $expectedHash = ((Get-Content "$Iso.sha256") -split '\s+')[0].ToUpper()
    Say "target: disk $DiskNumber '$($disk.FriendlyName)' $([math]::Round($disk.Size/1GB,1)) GB on USB"
    Say "image:  $Iso ($([math]::Round($isoLen/1MB)) MB)"

    # --- remove partitions so Windows lets go of the volumes
    Say 'clearing the stick...'
    if ($disk.PartitionStyle -ne 'RAW') { Clear-Disk -Number $DiskNumber -RemoveData -RemoveOEM -Confirm:$false }
    try { Set-Disk -Number $DiskNumber -IsOffline $true } catch { Say "  (removable stick: can't go offline, fine - it has no volumes now)" }
    Start-Sleep 1

    Add-Type -TypeDefinition @'
using System; using System.IO; using System.Runtime.InteropServices; using Microsoft.Win32.SafeHandles;
public static class RawDisk {
    [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)]
    static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr sec, uint disp, uint flags, IntPtr tmpl);
    public static FileStream Open(string path, bool write) {
        // GENERIC_READ|GENERIC_WRITE, share read/write, OPEN_EXISTING, FILE_FLAG_WRITE_THROUGH
        var h = CreateFile(path, write ? 0xC0000000u : 0x80000000u, 3, IntPtr.Zero, 3, 0x80000000u, IntPtr.Zero);
        if (h.IsInvalid) throw new IOException("cannot open " + path + " (error " + Marshal.GetLastWin32Error() + ")");
        return new FileStream(h, write ? FileAccess.ReadWrite : FileAccess.Read, 4096, false);
    }
}
'@
    $dev = "\\.\PhysicalDrive$DiskNumber"
    $buf = New-Object byte[] (4MB)

    # --- write
    Say 'writing...'
    $src = [IO.File]::OpenRead($Iso)
    $dst = [RawDisk]::Open($dev, $true)
    $done = 0L; $lastPct = -1; $sw = [Diagnostics.Stopwatch]::StartNew()
    while (($n = $src.Read($buf, 0, $buf.Length)) -gt 0) {
        if ($n % 512) { $n += 512 - ($n % 512); }   # pad the last block to a whole sector
        $dst.Write($buf, 0, $n); $done += $n
        $pct = [int](100 * $done / $isoLen)
        if ($pct -ne $lastPct -and $pct % 5 -eq 0) { Say ('  {0}%  ({1:N1} MB/s)' -f $pct, ($done / 1MB / [math]::Max($sw.Elapsed.TotalSeconds, 0.1))); $lastPct = $pct }
    }
    $dst.Flush(); $dst.Dispose(); $src.Dispose()
    Say ("written in {0:N0} s" -f $sw.Elapsed.TotalSeconds)

    # --- verify: hash exactly the ISO's length back off the stick
    Say 'verifying (reading it back)...'
    $rd = [RawDisk]::Open($dev, $false)
    $sha = [Security.Cryptography.SHA256]::Create()
    $left = $isoLen
    while ($left -gt 0) {
        $want = [int][math]::Min($buf.Length, $left)
        $toRead = $want; if ($toRead % 512) { $toRead += 512 - ($toRead % 512) }
        $got = 0
        while ($got -lt $toRead) { $r = $rd.Read($buf, $got, $toRead - $got); if ($r -le 0) { throw 'short read' }; $got += $r }
        [void]$sha.TransformBlock($buf, 0, $want, $null, 0); $left -= $want
    }
    [void]$sha.TransformFinalBlock($buf, 0, 0); $rd.Dispose()
    $got = ([BitConverter]::ToString($sha.Hash) -replace '-', '')
    try { Set-Disk -Number $DiskNumber -IsOffline $false } catch {}
    if ($got -ne $expectedHash) { throw "VERIFY FAILED: stick has $got, ISO is $expectedHash" }
    Say "verified OK - sha256 $got"
    Say 'DONE'
} catch {
    Say "ERROR: $($_.Exception.Message)"
    try { Set-Disk -Number $DiskNumber -IsOffline $false } catch {}
    exit 1
}
