@rem process: processes: list, kill, wait, priority. nkcmd package, PowerShell build, ABI 1..1
@rem nkcmd-features: list self kill wait priority
@if not defined NKCMD_VER (@echo process - part of nkcmd. Install it with: nkcmd pm add process, then: nkcmd process --help>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -1&@goto :eof)
@set /a ".process.bad=((NKCMD_VER-1)|(1-NKCMD_VER))>>31"
@if not "%.process.bad%" == "0" (@set ".process.bad="&@echo process: needs nkcmd ABI 1, this nkcmd has ABI %NKCMD_VER%>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -5&@goto :eof)
@set ".process.bad="&@set "NK_SELF=%~f0"&@set NK_ARGS=%*
@"%WinDir%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:NK_SELF);iex $t.Substring($t.IndexOf('#PS'+'-BEGIN'))"
@rem the main script is a .cmd, so "set" clears the errorlevel even in this .bat: give it back in the same line
@set "NK_SELF="&@set "NK_ARGS="&@"%WinDir%\System32\cmd.exe" /D /C exit /b %ERRORLEVEL%
@goto :eof
#PS-BEGIN
$ErrorActionPreference = 'Stop'
$PKG = 'process'
# PowerShell 2.0 compatible. Exit codes with "exit N" (also from functions); [Environment]::Exit costs seconds.
function Say([string]$s) { [Console]::Out.WriteLine($s) }
function Warn([string]$s) { [Console]::Error.WriteLine("${PKG}: $s") }
function Fail([string]$s) { Warn $s; exit -1 }
function IsHelp([string]$x) { $x -eq '--help' -or $x -eq '-h' -or $x -eq '/?' -or $x -eq '-?' }
$argv = @(); foreach ($m in [regex]::Matches([string]$env:NK_ARGS, '"([^"]*)"|(\S+)')) { if ($m.Groups[1].Success) { $argv += $m.Groups[1].Value } else { $argv += $m.Groups[2].Value } }
$CMD = ''; if ($argv.Count) { $CMD = $argv[0] }
$a = @($argv | Select-Object -Skip 1)
# native code is compiled once into %LOCALAPPDATA%\nkcmd.cli\native, named by a hash of its source
function Use-Native([string]$code, [string]$type) {
  if ($type -as [type]) { return }
  $dir = Join-Path $env:LOCALAPPDATA 'nkcmd.cli\native'
  $sha = [BitConverter]::ToString([Security.Cryptography.SHA1]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($code))).Replace('-', '').Substring(0, 16)
  $dll = Join-Path $dir "$PKG-$sha.dll"
  if (-not (Test-Path $dll)) {
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory $dir | Out-Null }
    $tmp = "$dll.$PID.tmp"
    Add-Type -TypeDefinition $code -OutputAssembly $tmp -OutputType Library
    try { Move-Item $tmp $dll -Force } catch { $dll = $tmp }
  }
  if (-not ($type -as [type])) { Add-Type -Path $dll }
}
function Help {
  Say 'process - processes: list, kill, wait, priority'
  Say '  process [name|pid...] [--cmd]      <pid> <name> [command line]; errorlevel = count'
  Say '  process self                       <pid> <name> of the cmd.exe that runs nkcmd; errorlevel = that pid'
  Say '  process <name|pid...> kill         <pid> OK|FAIL KILL [REASON]; errorlevel = failures'
  Say '  process <name|pid...> wait [--timeout <sec>]   waits until none is left; errorlevel 0, or 1 on timeout'
  Say '  process <name|pid...> priority idle|below|normal|above|high|realtime   <pid> OK|FAIL PRIORITY'
  Say '  a name matches with or without .exe, in any case'
}
$PRIO = @{ 'idle' = 64; 'below' = 16384; 'normal' = 32; 'above' = 32768; 'high' = 128; 'realtime' = 256 }
$cmdline = $false; $timeout = -1; $rest = @()
for ($i = 0; $i -lt $a.Count; $i++) {
  $x = $a[$i]
  if (IsHelp $x) { Help; exit 0 }
  if ($x -eq '--cmd') { $cmdline = $true; continue }
  if ($x -eq '--timeout') { if ($i + 1 -ge $a.Count -or $a[$i + 1] -notmatch '^\d+$') { Fail '--timeout needs seconds' }; $i++; $timeout = [int]$a[$i]; continue }
  if ($x.StartsWith('--')) { Fail "unknown option $x" }
  $rest += $x
}
function All { @(Get-WmiObject Win32_Process | Sort-Object { [int]$_.ProcessId }) }
function Match($list, $targets) {
  if (-not $targets.Count) { return $list }
  @($list | Where-Object { $p = $_; @($targets | Where-Object { if ($_ -match '^\d+$') { [int]$p.ProcessId -eq [int]$_ } else { $p.Name -eq $_ -or $p.Name -eq "$_.exe" } }).Count })
}
if ($rest.Count -eq 1 -and $rest[0].ToLower() -eq 'self') {
  # powershell is started by the batch build, whose cmd.exe runs nkcmd: that is the parent of this process
  $me = Get-WmiObject Win32_Process -Filter "ProcessId=$PID"
  $caller = $null; if ($me) { $caller = Get-WmiObject Win32_Process -Filter "ProcessId=$($me.ParentProcessId)" }
  if (-not $caller) { Fail 'cannot find the calling process' }
  Say ("{0} {1}" -f $caller.ProcessId, $caller.Name); exit ([int]$caller.ProcessId)
}
$verb = $null; $arg = $null
if ($rest.Count -ge 2 -and $rest[$rest.Count - 2].ToLower() -eq 'priority') {
  $arg = $rest[$rest.Count - 1].ToLower(); $verb = 'priority'; $rest = @($rest | Select-Object -First ($rest.Count - 2))
  if (-not $PRIO.ContainsKey($arg)) { Fail "unknown priority $arg" }
} elseif ($rest.Count -and $rest[$rest.Count - 1] -match '^(kill|wait)$') { $verb = $rest[$rest.Count - 1].ToLower(); $rest = @($rest | Select-Object -First ($rest.Count - 1)) }
if ($verb -and -not $rest.Count) { Fail "$verb needs a name or a pid" }
$list = @(Match (All) $rest)
if (-not $verb) {
  foreach ($p in $list) { $line = "{0} {1}" -f $p.ProcessId, $p.Name; if ($cmdline -and $p.CommandLine) { $line += ' ' + $p.CommandLine }; Say $line }
  exit $list.Count
}
if ($verb -eq 'wait') {
  $end = $null; if ($timeout -ge 0) { $end = (Get-Date).AddSeconds($timeout) }
  while (@(Match (All) $rest).Count) { if ($end -and (Get-Date) -gt $end) { exit 1 }; Start-Sleep -Milliseconds 250 }
  exit 0
}
$fails = 0; $V = $verb.ToUpper()
foreach ($t in $rest) { if (-not @(Match $list @($t)).Count) { Say "$t FAIL $V NOTFOUND"; $fails++ } }
foreach ($p in $list) {
  try { if ($verb -eq 'kill') { $rc = $p.Terminate().ReturnValue } else { $rc = $p.SetPriority($PRIO[$arg]).ReturnValue } } catch { $rc = -1 }
  if ($rc -eq 0) { Say "$($p.ProcessId) OK $V" }
  else { $why = "ERROR_$rc"; if ($rc -eq 2) { $why = 'ACCESS_DENIED' }; Say "$($p.ProcessId) FAIL $V $why"; $fails++ }
}
exit $fails
