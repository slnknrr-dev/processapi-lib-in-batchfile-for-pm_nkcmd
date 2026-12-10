@rem process tests through nkcmd. Usage: tests\test-process.cmd   (errorlevel = number of failed checks)
@rem Works on a temporary copy of nkcmd.cmd with its own LOCALAPPDATA.
@setlocal
@set "NK=%NKCMD%"
@if not defined NK set "NK=%~dp0..\..\..\nkcmd-cli-in-batchfile-for-sysadmin\main\nkcmd.cmd"
@set "T=%TEMP%\process-test-%RANDOM%%RANDOM%"
@mkdir "%T%\lad"
@set "LOCALAPPDATA=%T%\lad"
@copy /y "%NK%" "%T%\nkcmd.cmd" >NUL
@set "N=%T%\nkcmd.cmd"
@set /a "FAILS=0, CHECKS=0"
@call "%~dp0..\build.cmd" >NUL
@call :rc 0 "build"
@call "%N%" pm add "%~dp0..\dist\process.nkpkg" >NUL
@call :rc 0 "pm add"
@rem every check runs once per build: NKCMD_HOST puts that build first, and a command it lacks (-9) still reaches the other
@for %%H in (js ps) do @call :suite %%H
@set "NKCMD_HOST="
@echo # %CHECKS% checks, %FAILS% failed
@rmdir /s /q "%T%" 2>NUL
@endlocal&@exit /b %FAILS%

:suite
@set "NKCMD_HOST=%~1"
@echo # build: %~1
@call "%N%" pm ls >"%T%\o.txt"
@call :has "+%~1 " "the %~1 build is installed"
@call "%N%" process --help >"%T%\o.txt"
@call :rc 0 "--help"
@call :first "process - processes: list, kill, wait, priority" "--help: first line"
@call "%N%" process --no-such-option >NUL 2>NUL
@call :rc -1 "unknown option: -1"

@"%WinDir%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command "(Start-Process -FilePath ping.exe -ArgumentList '-n','30','127.0.0.1' -WindowStyle Hidden -PassThru).Id" >"%T%\pid.txt"
@set /p P=<"%T%\pid.txt"
@call "%N%" process %P% >"%T%\o.txt"
@call :rc 1 "a pid is found"
@"%WinDir%\System32\findstr.exe" /i /r /c:"^%P% ping.exe$" "%T%\o.txt" >NUL && (@call :ok "line: pid and name") || (@call :fail "line: pid and name")
@call "%N%" process %P% --cmd >"%T%\o.txt"
@call :has "127.0.0.1" "--cmd adds the command line"
@call "%N%" process %P% priority below >"%T%\o.txt"
@call :first "%P% OK PRIORITY" "priority"
@call "%N%" process %P% kill >"%T%\o.txt"
@call :rc 0 "kill: 0 failures"
@call :first "%P% OK KILL" "kill: line"
@call "%N%" process %P% wait --timeout 5 >NUL
@call :rc 0 "wait: the process is gone"
@call "%N%" process 999999 kill >"%T%\o.txt"
@call :rc 1 "kill of a missing pid: 1 failure"
@call :first "999999 FAIL KILL NOTFOUND" "kill of a missing pid: line"
@call "%N%" process self >"%T%\o.txt"
@set "RC=%ERRORLEVEL%"
@"%WinDir%\System32\findstr.exe" /i /r /c:"^%RC% cmd.exe$" "%T%\o.txt" >NUL && (@call :ok "self: the cmd.exe of this batch, errorlevel = pid") || (@call :fail "self: the cmd.exe of this batch, errorlevel = pid (%RC%)")
@call "%N%" process no-such-process-name >"%T%\o.txt"
@call :rc 0 "a missing name: 0"
@call "%N%" process x priority loud >NUL 2>NUL
@call :rc -1 "an unknown priority: -1"

@goto :eof

:rc
@set "GOT=%ERRORLEVEL%"
@if "%GOT%" == "%~1" (@call :ok "%~2") else (@call :fail "%~2 (errorlevel %GOT%)")
@goto :eof

:first
@set "GOT="
@set /p GOT=<"%T%\o.txt"
@if "%GOT%" == "%~1" (@call :ok "%~2") else (@call :fail "%~2 (got: %GOT%)")
@goto :eof

:lines
@for /f %%C in ('@type "%T%\o.txt" ^| "%WinDir%\System32\find.exe" /c /v ""') do @set "GOT=%%C"
@if "%GOT%" == "%~1" (@call :ok "%~2") else (@call :fail "%~2 (lines: %GOT%)")
@goto :eof

:has
@"%WinDir%\System32\findstr.exe" /l /c:"%~1" "%T%\o.txt" >NUL && (@call :ok "%~2") || (@call :fail "%~2")
@goto :eof

:ok
@set /a "CHECKS+=1"
@echo ok %CHECKS% - [%NKCMD_HOST%] %~1
@goto :eof

:fail
@set /a "CHECKS+=1, FAILS+=1"
@echo not ok %CHECKS% - [%NKCMD_HOST%] %~1
@goto :eof
