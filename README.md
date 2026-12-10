# process: processes: list, kill, wait, priority for nkcmd

| field | value |
|---|---|
| kind | package |
| name | process |
| version | 0.1.0 |
| category | system |
| builds | js ps |
| abi | 1 |

Lists processes with their pids, kills them, waits until they end, changes their priority, and finds the pid of the batch file's own `cmd.exe`, which batch cannot easily do on its own. A package for [nkcmd](https://github.com/slnknrr-dev/nkcmd-cli-in-batchfile-for-sysadmin), the command set for Windows in one batch file: it does nothing on its own, run it through `nkcmd`. Builds: JScript, PowerShell. nkcmd runs the faster build first and passes a command it lacks to the other one; `--help` comes from the build with more features (`nkcmd pm ls` shows them). `NKCMD_HOST=js` or `NKCMD_HOST=ps` puts that build first.

## Install

```bat
nkcmd pm add process
```

From a local file instead of the index: `nkcmd pm add process.nkpkg` (built by `build.cmd` or downloaded from the releases).

## Use

```
nkcmd process [name|pid...] [--cmd]      <pid> <name> [command line]; errorlevel = count
nkcmd process self                       <pid> <name> of the cmd.exe that runs nkcmd; errorlevel = that pid
nkcmd process <name|pid...> kill         <pid> OK|FAIL KILL [REASON]; errorlevel = failures
nkcmd process <name|pid...> wait [--timeout <sec>]   waits until none is left; errorlevel 0, or 1 on timeout
nkcmd process <name|pid...> priority idle|below|normal|above|high|realtime   <pid> OK|FAIL PRIORITY

a name matches with or without .exe, in any case
```

```bat
call nkcmd process notepad
if errorlevel 1 echo notepad is running
call nkcmd process self
set "mypid=%errorlevel%"
```

The data comes from WMI (`Win32_Process`). Killing or changing the priority of another user's process needs an elevated prompt (`FAIL ... ACCESS_DENIED`).

From another batch file, call it with `call nkcmd process ...`. `for /f` reads the output but loses the errorlevel; read the errorlevel from a direct `call`. An errorlevel below zero is an error of nkcmd or of the call: -1 bad arguments, -5 not supported by this Windows.

## Build and test

```bat
build.cmd                 :: dist\process.nkpkg from every src\process.<host>.bat; version from the table above
tests\test-process.cmd      :: errorlevel = failed checks
```

Both use `nkcmd.cmd` from the `NKCMD` variable or from the nkcmd repository next to this one.

## Release

`.github/workflows/release.yml` tests and builds on every push to `main`. When the version in the table above has no release yet, it creates `v<version>` with `process.nkpkg` and `SHA256SUMS` and tells the nkcmd index (optional secret `NKCMD_DISPATCH_TOKEN`; without it the index finds the release within 15 minutes). The repository carries the topic `nkcmd-package`.

## License

MIT, see [LICENSE](LICENSE).
