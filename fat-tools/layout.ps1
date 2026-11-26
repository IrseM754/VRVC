param([string]$m)
Add-Type @"
using System; using System.Runtime.InteropServices;
public class WL { [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int hh,bool r); }
"@
$c=[IntPtr]1245338; $f=[IntPtr]1968532
if ($m -eq 'side') {
  [WL]::ShowWindow($f,9)|Out-Null; [WL]::MoveWindow($f,-7,0,914,1047,$true)|Out-Null
  [WL]::ShowWindow($c,9)|Out-Null; [WL]::MoveWindow($c,893,0,1034,1047,$true)|Out-Null
  [WL]::SetForegroundWindow($c)|Out-Null
} else {
  [WL]::ShowWindow($f,3)|Out-Null; [WL]::SetForegroundWindow($f)|Out-Null
}
"ok $m"
