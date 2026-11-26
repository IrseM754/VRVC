param([string]$w)
Add-Type @"
using System; using System.Runtime.InteropServices;
public class FG { [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); }
"@
$p = if ($w -eq 'c') { 'CODESYS' } else { 'Factory IO' }
$h = (Get-Process -Name $p | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1).MainWindowHandle
for ($i = 0; $i -lt 6; $i++) {
    [FG]::keybd_event(0x12,0,0,[UIntPtr]::Zero); [FG]::keybd_event(0x12,0,2,[UIntPtr]::Zero)
    [FG]::ShowWindow($h,6) | Out-Null; [FG]::ShowWindow($h,3) | Out-Null   # minimise + maximise beats the foreground lock
    [FG]::SetForegroundWindow($h) | Out-Null
    Start-Sleep -m 400
    if ([FG]::GetForegroundWindow() -eq $h) { break }
}
"$([FG]::GetForegroundWindow() -eq $h) $h"
