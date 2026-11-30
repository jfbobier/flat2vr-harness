# f2v desktop daemon. Runs hidden in the logged-on desktop session (started by "f2v daemon start" through a scheduled
# task), because an SSH session has no desktop: screenshots and SendInput only work from here.
# Protocol: f2v writes one request line to <Dir>\req.txt (written as req.tmp, then renamed); the answer goes to
# <Dir>\done.txt: "ok", "nogame", "nofocus" or "err <message>".
#   shot <path.png>                      screenshot of the whole virtual screen
#   key <Name> [holdMs]                  key press (System.Windows.Forms.Keys name: Space, Return, Up, W, F8 ...)
#   mouse <dx> <dy> [steps] [stepMs]     relative mouse motion, split into steps
#   focus                                bring the game window to the front (no input)
#   ping | quit
# Input safety: keys and mouse go ONLY to the game's own window (process Proc, title starting with Title, from
# <Dir>\daemon.cfg), brought to the front first. Without that window the answer is "nogame"; if Windows refuses to
# bring it to the front, "nofocus". In both cases nothing is sent.
# One resident process: no new window per request, so the game keeps the focus.
param([string]$Dir = 'C:\temp\f2v')
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public class F2V {
  [StructLayout(LayoutKind.Sequential)] public struct KI { public ushort vk, scan; public uint flags, time; public IntPtr extra; }
  [StructLayout(LayoutKind.Sequential)] public struct MI { public int dx, dy; public uint data, flags, time; public IntPtr extra; }
  [StructLayout(LayoutKind.Explicit)] public struct IU { [FieldOffset(0)] public KI ki; [FieldOffset(0)] public MI mi; }
  [StructLayout(LayoutKind.Sequential)] public struct IN { public uint type; public IU u; }
  [DllImport("user32.dll")] public static extern uint SendInput(uint n, IN[] i, int sz);
  [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint c, uint t);
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool attach);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  // Windows lets a background process take the foreground only in some cases: attach to the foreground window's input
  // thread for the switch. The caller must still check GetForegroundWindow() afterwards and send nothing if it failed.
  public static void Focus(IntPtr h) {
    IntPtr fg = GetForegroundWindow();
    if (fg == h) return;
    uint pid; uint fgThread = GetWindowThreadProcessId(fg, out pid); uint me = GetCurrentThreadId();
    bool attached = fgThread != 0 && fgThread != me && AttachThreadInput(me, fgThread, true);
    if (IsIconic(h)) ShowWindow(h, 9);   // SW_RESTORE only when minimised (it would un-maximise a maximised window)
    BringWindowToTop(h); SetForegroundWindow(h);
    if (attached) AttachThreadInput(me, fgThread, false);
  }
  // The game's own window: a top-level window of process pid whose title starts with prefix. A VR runtime loaded into
  // the game process (an OpenXR simulator, for instance) owns other windows, so the process's main window is not enough.
  public static IntPtr FindByTitle(uint pid, string prefix) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p != pid) return true;
      var sb = new System.Text.StringBuilder(256); GetWindowText(h, sb, 256);
      if (sb.ToString().StartsWith(prefix, StringComparison.OrdinalIgnoreCase)) { found = h; return false; }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  public static void Move(int dx, int dy) {
    IN[] a = new IN[1]; a[0].type = 0; a[0].u.mi.dx = dx; a[0].u.mi.dy = dy; a[0].u.mi.flags = 1; // MOUSEEVENTF_MOVE, relative
    SendInput(1, a, Marshal.SizeOf(typeof(IN)));
  }
  public static void Key(ushort vk, bool up, bool ext) {
    IN[] a = new IN[1]; a[0].type = 1; a[0].u.ki.scan = (ushort)MapVirtualKey(vk, 0);
    a[0].u.ki.flags = 8u | (up ? 2u : 0u) | (ext ? 1u : 0u);   // scan codes: games reading raw input see them too
    SendInput(1, a, Marshal.SizeOf(typeof(IN)));
  }
}
"@
$cfg = @{}
if (Test-Path "$Dir\daemon.cfg") {
  Get-Content "$Dir\daemon.cfg" | ForEach-Object { $k, $v = $_ -split '=', 2; if ($k) { $cfg[$k.Trim()] = "$v".Trim() } }
}
function Answer($text) { Set-Content -Path "$Dir\done.txt" -Value $text -Encoding ASCII }
function GameWindow {
  if (-not $cfg['Proc']) { return [IntPtr]::Zero }
  foreach ($gp in @(Get-Process -Name $cfg['Proc'] -ErrorAction SilentlyContinue)) {
    $h = [F2V]::FindByTitle([uint32]$gp.Id, [string]$cfg['Title'])
    if ($h -ne [IntPtr]::Zero) { return $h }
  }
  return [IntPtr]::Zero
}
$extended = @('Up', 'Down', 'Left', 'Right', 'Insert', 'Delete', 'Home', 'End', 'PageUp', 'PageDown')
while ($true) {
  if (Test-Path "$Dir\req.txt") {
    $line = Get-Content "$Dir\req.txt" -TotalCount 1; Remove-Item "$Dir\req.txt" -Force
    $p = "$line" -split ' '
    try {
      switch ($p[0]) {
        'ping' { Answer 'ok' }
        'quit' { Answer 'ok'; exit }
        'shot' {
          $b = [System.Windows.Forms.SystemInformation]::VirtualScreen
          $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
          $g = [System.Drawing.Graphics]::FromImage($bmp)
          $g.CopyFromScreen($b.Left, $b.Top, 0, 0, $bmp.Size)
          $bmp.Save($p[1], [System.Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $bmp.Dispose()
          Answer 'ok'
        }
        'focus' {   # bring the game window to the front, send nothing
          $gh = GameWindow
          if ($gh -eq [IntPtr]::Zero) { Answer 'nogame'; break }
          [F2V]::Focus($gh); Start-Sleep -Milliseconds 300
          if ([F2V]::GetForegroundWindow() -eq $gh) { Answer 'ok' } else { Answer 'nofocus' }
        }
        { $_ -in 'key', 'mouse' } {
          $gh = GameWindow
          if ($gh -eq [IntPtr]::Zero) { Answer 'nogame'; break }
          if ([F2V]::GetForegroundWindow() -ne $gh) { [F2V]::Focus($gh); Start-Sleep -Milliseconds 300 }
          # Never type into another application: if the game is not in front now, send nothing.
          if ([F2V]::GetForegroundWindow() -ne $gh) { Answer 'nofocus'; break }
          if ($p[0] -eq 'key') {
            $vk = [int][System.Windows.Forms.Keys]::Parse([System.Windows.Forms.Keys], $p[1])
            $hold = if ($p.Count -gt 2) { [int]$p[2] } else { 80 }
            [F2V]::Key($vk, $false, $extended -contains $p[1]); Start-Sleep -Milliseconds $hold; [F2V]::Key($vk, $true, $extended -contains $p[1])
          } else {
            $n = if ($p.Count -gt 3) { [int]$p[3] } else { 10 }; $ms = if ($p.Count -gt 4) { [int]$p[4] } else { 10 }
            for ($i = 0; $i -lt $n; $i++) { [F2V]::Move([int]($p[1] / $n), [int]($p[2] / $n)); Start-Sleep -Milliseconds $ms }
          }
          Answer 'ok'
        }
        default { Answer "err unknown request '$($p[0])'" }
      }
    } catch { Answer "err $_" }
  }
  Start-Sleep -Milliseconds 100
}
