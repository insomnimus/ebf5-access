# Launched by dev.ps1 under 32-bit Windows PowerShell, once per dev session.
param([Parameter(Mandatory)][int]$ProcessId)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../.tools/dev").Path
$game = Get-Process -Id $ProcessId
if ($game.ProcessName -notin 'Epic Battle Fantasy 5', 'AccessDev' -or [Environment]::Is64BitProcess) {
    throw 'Expected an AIR game process and a 32-bit monitor.'
}
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class HangSnapshot {
    [DllImport("Dbghelp.dll", SetLastError=true)]
    public static extern bool MiniDumpWriteDump(IntPtr process, int pid, IntPtr file,
        int flags, IntPtr exception, IntPtr user, IntPtr callback);
}
'@

function Save-HangSnapshot($Path) {
    $stream = [IO.File]::Open($Path, 'CreateNew', 'Write')
    try {
        if (![HangSnapshot]::MiniDumpWriteDump($game.Handle, $ProcessId,
                $stream.SafeFileHandle.DangerousGetHandle(), 0, 0, 0, 0)) {
            throw [ComponentModel.Win32Exception]::new([Runtime.InteropServices.Marshal]::GetLastWin32Error())
        }
    } finally { $stream.Dispose() }
}

$armed = $true
$failures = 0
while (!$game.WaitForExit(2000)) {
    $game.Refresh()
    if ($game.Responding) {
        $armed = $true
        $failures = 0
        continue
    }
    if (!$armed -or (++$failures -lt 2) -or $game.HasExited) { continue }
    $armed = $false
    $folder = "$root/hangs/$(Get-Date -Format yyyyMMdd-HHmmss)-$ProcessId"
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    foreach ($name in 'activity.previous.jsonl', 'activity.jsonl') {
        if (Test-Path "$root/$name") {
            Copy-Item "$root/$name" $folder -ErrorAction Continue
        }
    }
    foreach ($sample in 1,2) {
        if ($game.HasExited) { break }
        $game.Refresh()
        $game | Select-Object Id,ProcessName,StartTime,CPU,WorkingSet64,HandleCount |
            Format-List | Out-File "$folder/threads-$sample.txt"
        $game.Threads | Select-Object Id,ThreadState,WaitReason,TotalProcessorTime |
            Format-Table | Out-File "$folder/threads-$sample.txt" -Append
        try { Save-HangSnapshot "$folder/game-$sample.dmp" }
        catch { $_ | Out-File "$folder/errors.txt" -Append }
        if ($sample -eq 1 -and $game.WaitForExit(2000)) { break }
    }
}
