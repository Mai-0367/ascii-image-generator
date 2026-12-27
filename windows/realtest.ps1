# 像真人一样用一遍：安装 → 桌面图标打开 → 选图 → 点一块换画法 → 滚轮放大 → 另存为 → 关掉再开 → 卸载。每步截图到 t1
$ErrorActionPreference = 'Stop'; $o = "$pwd/t1"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class M {
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void mouse_event(uint f, int x, int y, int d, UIntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  public struct R { public int L, T, Rt, B; }
  public static void Click(int x, int y) { SetCursorPos(x - 3, y); System.Threading.Thread.Sleep(80); SetCursorPos(x, y); System.Threading.Thread.Sleep(120); mouse_event(2, 0, 0, 0, UIntPtr.Zero); System.Threading.Thread.Sleep(60); mouse_event(4, 0, 0, 0, UIntPtr.Zero); }
  public static void Wheel(int d) { mouse_event(0x800, 0, 0, d, UIntPtr.Zero); }
}
'@
function Shot($n) { $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; [Drawing.Graphics]::FromImage($m).CopyFromScreen(0, 0, 0, 0, $m.Size); $m.Save("$o/$n.png") }
function Keys($k) { [Windows.Forms.SendKeys]::SendWait($k) }
function App { Get-Process | Where-Object { $_.MainWindowTitle -eq 'ASCII图片生成' } | Select-Object -First 1 }
function Need($n, $c) { if ($c) { "ok  $n" } else { Shot 'fail'; throw "没通过：$n" } }

$t = Get-Date; Start-Process ./ASCII-Image-Generator-Setup.exe '/VERYSILENT /TASKS=desk' -Wait; "安装 $([int]((Get-Date) - $t).TotalSeconds) 秒"
$lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ASCII图片生成.lnk'; Need '桌面图标' (Test-Path $lnk)
$t = Get-Date; Start-Process $lnk; while (-not (App) -and ((Get-Date) - $t).TotalSeconds -lt 40) { Start-Sleep -Milliseconds 200 }; Need '从桌面图标打开' (App); "出现窗口 $([int]((Get-Date) - $t).TotalMilliseconds) 毫秒"
Start-Sleep 12; Shot '1-打开'; $a = App; [void][M]::SetForegroundWindow($a.MainWindowHandle); Start-Sleep 1
Keys '^o'; Start-Sleep 3; Shot '2-选图'; Keys "$pwd\a.png"; Keys '{ENTER}'; Start-Sleep 28; Shot '3-分好块'
$r = New-Object M+R; [void][M]::GetWindowRect($a.MainWindowHandle, [ref]$r); $w = $r.Rt - $r.L; $h = $r.B - $r.T; "窗口 $w x $h"
[M]::Click($r.L + 460, $r.T + 530); Start-Sleep 3; Shot '4-点一块'
[M]::Click($r.Rt - 240, $r.T + 310); Start-Sleep 3; Shot '5-换画法'
[M]::Click($r.L + 460, $r.T + 500); Start-Sleep 1; 1..3 | ForEach-Object { [M]::Wheel(120); Start-Sleep -Milliseconds 200 }; Start-Sleep 1; Shot '6-滚轮放大'
Keys '^s'; Start-Sleep 5; Shot '7-另存为'; Keys "$o\saved.svg"; Keys '{ENTER}'; Start-Sleep 5; Need '另存为 SVG' ((Test-Path "$o/saved.svg") -and (Get-Item "$o/saved.svg").Length -gt 50000)
[void][M]::SetForegroundWindow($a.MainWindowHandle); Start-Sleep 1; Keys '^e'; Start-Sleep 8; Keys "$o\saved.png"; Keys '{ENTER}'; Start-Sleep 5; Need '另存为 PNG' (Test-Path "$o/saved.png")
[void](App).CloseMainWindow(); Start-Sleep 3; Need '能正常关掉' (-not (App)); Need '记住窗口' (Test-Path "$env:LOCALAPPDATA/ASCII图片生成/window.json")
$d = "$env:LOCALAPPDATA/Programs/ASCII-Image-Generator"; Start-Process "$d/unins000.exe" '/VERYSILENT' -Wait; Start-Sleep 4; Need '能卸载干净' (-not (Test-Path "$d/ASCII图片生成.exe") -and -not (Test-Path $lnk))
