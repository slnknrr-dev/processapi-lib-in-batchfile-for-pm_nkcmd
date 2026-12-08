@if (@X)==(@Y) @end /* process: processes: list, kill, wait, priority. nkcmd package, JScript build, ABI 1..1
@rem nkcmd-features: list self kill wait priority
@if not defined NKCMD_VER (@echo process - part of nkcmd. Install it with: nkcmd pm add process>&2&@echo.>&2&@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%~f0" process --help 1>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -1&@goto :eof)
@set /a ".process.bad=((NKCMD_VER-1)|(1-NKCMD_VER))>>31"
@if not "%.process.bad%" == "0" (@set ".process.bad="&@echo process: needs nkcmd ABI 1, this nkcmd has ABI %NKCMD_VER%>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -5&@goto :eof)
@set ".process.bad="
@if exist "%~dpn0.js" (@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%~dpn0.js" %*) else (@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%~f0" %*)
@goto :eof
*/
var A = WScript.Arguments, a = [];
for (var i = 1; i < A.length; i++) a.push(A(i));
function say(s) { try { WScript.StdOut.WriteLine(s); } catch (e) { s = String(s); for (var j = 0; j < s.length; j++) { try { WScript.StdOut.Write(s.charAt(j)); } catch (x) { WScript.StdOut.Write("?"); } } WScript.StdOut.WriteLine(""); } }
function fail(s) { WScript.StdErr.WriteLine("process: " + s); WScript.Quit(-1); }
function help() {
  say("process - processes: list, kill, wait, priority");
  say("  process [name|pid...] [--cmd]      <pid> <name> [command line]; errorlevel = count");
  say("  process self                       <pid> <name> of the cmd.exe that runs nkcmd; errorlevel = that pid");
  say("  process <name|pid...> kill         <pid> OK|FAIL KILL [REASON]; errorlevel = failures");
  say("  process <name|pid...> wait [--timeout <sec>]   waits until none is left; errorlevel 0, or 1 on timeout");
  say("  process <name|pid...> priority idle|below|normal|above|high|realtime   <pid> OK|FAIL PRIORITY");
  say("  a name matches with or without .exe, in any case");
}
var PRIO = { idle: 64, below: 16384, normal: 32, above: 32768, high: 128, realtime: 256 };
var wmi = GetObject("winmgmts:{impersonationLevel=impersonate}!\\\\.\\root\\cimv2");
function all() { var r = [], e = new Enumerator(wmi.ExecQuery("SELECT ProcessId, ParentProcessId, Name, CommandLine FROM Win32_Process")); for (; !e.atEnd(); e.moveNext()) r.push(e.item()); return r; }
function byPid(pid) { var e = new Enumerator(wmi.ExecQuery("SELECT * FROM Win32_Process WHERE ProcessId=" + pid)); return e.atEnd() ? null : e.item(); }
function match(list, targets) {
  if (!targets.length) return list;
  var r = [];
  for (var i = 0; i < list.length; i++) for (var j = 0; j < targets.length; j++) {
    var t = targets[j], p = list[i];
    if (/^\d+$/.test(t) ? p.ProcessId == +t : p.Name.toLowerCase() == t.toLowerCase() || p.Name.toLowerCase() == t.toLowerCase() + ".exe") { r.push(p); break; }
  }
  return r.sort(function (x, y) { return x.ProcessId - y.ProcessId; });
}
var rest = [], cmdline = false, timeout = -1;
for (var i = 0; i < a.length; i++) {
  if (a[i] == "--help" || a[i] == "-h" || a[i] == "/?" || a[i] == "-?") { help(); WScript.Quit(0); }
  if (a[i] == "--cmd") cmdline = true;
  else if (a[i] == "--timeout") { if (!/^\d+$/.test(a[i + 1] || "")) fail("--timeout needs seconds"); timeout = +a[++i]; }
  else if (a[i].substr(0, 2) == "--") fail("unknown option " + a[i]);
  else rest.push(a[i]);
}
if (rest.length == 1 && rest[0].toLowerCase() == "self") {
  // a child of this script tells its own pid's parent: cscript; the parent of cscript is the cmd.exe running nkcmd
  // the child waits on its standard input ("more") until it is closed, so WMI still sees it
  var x = new ActiveXObject("WScript.Shell").Exec('"' + new ActiveXObject("WScript.Shell").ExpandEnvironmentStrings("%WinDir%") + '\\System32\\cmd.exe" /d /c more');
  var child = byPid(x.ProcessID), me = child ? byPid(child.ParentProcessId) : null, caller = me ? byPid(me.ParentProcessId) : null;
  x.StdIn.Close();
  if (!caller) fail("cannot find the calling process");
  say(caller.ProcessId + " " + caller.Name);
  WScript.Quit(caller.ProcessId);
}
var verb = null, arg = null;
if (rest.length >= 2 && rest[rest.length - 2].toLowerCase() == "priority") { arg = rest.pop().toLowerCase(); verb = rest.pop().toLowerCase(); if (PRIO[arg] == null) fail("unknown priority " + arg); }
else if (rest.length && /^(kill|wait)$/i.test(rest[rest.length - 1])) verb = rest.pop().toLowerCase();
if (verb && !rest.length) fail(verb + " needs a name or a pid");
var list = match(all(), rest);
if (!verb) {
  for (var i = 0; i < list.length; i++) say(list[i].ProcessId + " " + list[i].Name + (cmdline && list[i].CommandLine ? " " + list[i].CommandLine : ""));
  WScript.Quit(list.length);
}
if (verb == "wait") {
  var end = timeout < 0 ? null : new Date().getTime() + timeout * 1000;
  while (match(all(), rest).length) { if (end && new Date().getTime() > end) WScript.Quit(1); WScript.Sleep(250); }
  WScript.Quit(0);
}
var fails = 0, V = verb.toUpperCase();
for (var j = 0; j < rest.length; j++) if (!match(list, [rest[j]]).length) { say(rest[j] + " FAIL " + V + " NOTFOUND"); fails++; }
for (var i = 0; i < list.length; i++) {
  var p = list[i], rc;
  try { rc = verb == "kill" ? p.Terminate() : p.SetPriority(PRIO[arg]); } catch (e) { rc = -1; }
  if (rc == 0) say(p.ProcessId + " OK " + V);
  else { say(p.ProcessId + " FAIL " + V + " " + (rc == 2 ? "ACCESS_DENIED" : "ERROR_" + rc)); fails++; }
}
WScript.Quit(fails);
