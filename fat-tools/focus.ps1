param([string]$w)
Add-Type @"
using System; using System.Runtime.InteropServices;
public class WF { [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); }
"@
$h = if ($w -eq 'c') { [IntPtr]1245338 } else { [IntPtr]1968532 }
[WF]::ShowWindow($h,3) | Out-Null
[WF]::SetForegroundWindow($h)
