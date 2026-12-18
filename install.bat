@echo off
setlocal DisableDelayedExpansion EnableExtensions

rem Tenacior protocols installer: copies the agent config into Devin's global
rem config directory, replacing what is already there.
rem Usage: install.bat [target-root]    (default: %APPDATA%\devin)
rem Delayed expansion stays off so values containing ! survive assignment;
rem output that embeds paths goes through :say, which enables it locally so
rem & and friends in paths cannot break the parser.

set "SCRIPT_DIR=%~dp0"
set "RAW_QUOTED=%1"
set "TARGET_ROOT=%~1"

if not defined TARGET_ROOT (
  if defined RAW_QUOTED (
    set "SAY=error: target root is empty; pass a directory as the first argument, or leave it off to use %APPDATA%\devin"
    call :say_err
    exit /b 1
  )
  if not defined APPDATA (
    set "SAY=error: APPDATA is not set and no target root was given."
    call :say_err
    set "SAY=       Pass the target root as the first argument, e.g.: install.bat C:\Users\you\AppData\Roaming\devin"
    call :say_err
    exit /b 1
  )
  set "TARGET_ROOT=%APPDATA%\devin"
)

if "%TARGET_ROOT:~-1%"=="\" set "TARGET_ROOT=%TARGET_ROOT:~0,-1%"
if not defined TARGET_ROOT (
  set "SAY=error: refusing to use the filesystem root as the target root; pass a real directory like %APPDATA%\devin"
  call :say_err
  exit /b 1
)
if "%TARGET_ROOT%"=="\" (
  set "SAY=error: refusing to use the filesystem root as the target root; pass a real directory like %APPDATA%\devin"
  call :say_err
  exit /b 1
)

set "AGENTS_SRC=%SCRIPT_DIR%devin\AGENTS.md"
if not exist "%AGENTS_SRC%" (
  set "SAY=error: source file not found: %AGENTS_SRC%"
  call :say_err
  set "SAY=       The repo must contain devin\AGENTS.md; re-clone the repo or restore the file."
  call :say_err
  exit /b 1
)

echo Tenacior protocols installer
set "SAY=  repo:   %SCRIPT_DIR%"
call :say
set "SAY=  target: %TARGET_ROOT%"
call :say
echo.

call :ensure_dir "%TARGET_ROOT%" || exit /b 1
copy /Y "%AGENTS_SRC%" "%TARGET_ROOT%\AGENTS.md" >nul
if errorlevel 1 (
  set "SAY=error: could not write %TARGET_ROOT%\AGENTS.md"
  call :say_err
  set "SAY=       The target may be read-only, or a directory exists at that path."
  call :say_err
  exit /b 1
)
for %%F in ("%TARGET_ROOT%\AGENTS.md") do set "AGENTS_BYTES=%%~zF"
echo   AGENTS.md  written (%AGENTS_BYTES% bytes)

call :install_local || exit /b 1

set "TARGET_SKILLS=%TARGET_ROOT%\skills"
set "MANIFEST=%TARGET_SKILLS%\.tenacior-managed"
set "OLD_MANIFEST=%TARGET_SKILLS%\.rigiity-managed"
call :ensure_dir "%TARGET_SKILLS%" || exit /b 1
if exist "%OLD_MANIFEST%" if not exist "%MANIFEST%" (
  move /Y "%OLD_MANIFEST%" "%MANIFEST%" >nul
  if errorlevel 1 (
    set "SAY=error: could not migrate the old skill manifest from %OLD_MANIFEST% to %MANIFEST%"
    call :say_err
    set "SAY=       Check permissions in %TARGET_SKILLS%."
    call :say_err
    exit /b 1
  )
)

set /a PRUNED=0
if exist "%MANIFEST%" (
  for /f "usebackq delims=" %%M in ("%MANIFEST%") do call :prune_stale "%%M"
)

set /a TOTAL=0
set /a INSTALLED=0
set /a UPDATED=0
for /d %%D in ("%SCRIPT_DIR%*") do (
  if /i not "%%~nxD"==".git" if /i not "%%~nxD"=="devin" if exist "%%D\SKILL.md" (
    set /a TOTAL+=1
    if exist "%TARGET_SKILLS%\%%~nxD\" (
      set /a UPDATED+=1
    ) else (
      set /a INSTALLED+=1
      set "SAY=    installed skill: %%~nxD"
      call :say
    )
    robocopy "%%D" "%TARGET_SKILLS%\%%~nxD" /MIR /NFL /NDL /NJH /NJS /NP >nul
    if errorlevel 8 (
      call :robocopy_failed "%%~nxD" "%%D"
      exit /b 1
    )
  )
)

(for /d %%D in ("%SCRIPT_DIR%*") do if /i not "%%~nxD"==".git" if /i not "%%~nxD"=="devin" if exist "%%D\SKILL.md" echo %%~nxD) > "%MANIFEST%"
if not exist "%MANIFEST%" (
  set "SAY=error: could not write manifest file: %MANIFEST%"
  call :say_err
  set "SAY=       Check permissions on %TARGET_SKILLS%."
  call :say_err
  exit /b 1
)
if exist "%OLD_MANIFEST%" (
  del /F /Q "%OLD_MANIFEST%" >nul
  if errorlevel 1 (
    set "SAY=error: could not remove the old skill manifest at %OLD_MANIFEST%"
    call :say_err
    set "SAY=       Check permissions in %TARGET_SKILLS%."
    call :say_err
    exit /b 1
  )
)

if %TOTAL%==0 (
  echo   skills     none found in the repo ^(no top-level directory contains a SKILL.md^)
) else (
  echo   skills     %TOTAL% in repo: %INSTALLED% installed, %UPDATED% updated, %PRUNED% pruned
)

endlocal
exit /b 0

:say
setlocal EnableDelayedExpansion
echo(!SAY!
endlocal
exit /b 0

:say_err
setlocal EnableDelayedExpansion
>&2 echo(!SAY!
endlocal
exit /b 0

:ensure_dir
if exist "%~1\" exit /b 0
mkdir "%~1" 2>nul
if exist "%~1\" exit /b 0
set "SAY=error: could not create directory: %~1"
call :say_err
set "SAY=       Check permissions, or whether a file already exists at that path."
call :say_err
exit /b 1

:install_local
if not exist "%SCRIPT_DIR%devin\AGENTS.local.md" (
  echo   AGENTS.local.md  not present in repo; any existing local profile at the target is left untouched
  exit /b 0
)
copy /Y "%SCRIPT_DIR%devin\AGENTS.local.md" "%TARGET_ROOT%\AGENTS.local.md" >nul
if errorlevel 1 (
  set "SAY=error: could not write %TARGET_ROOT%\AGENTS.local.md"
  call :say_err
  set "SAY=       The target may be read-only, or a directory exists at that path."
  call :say_err
  exit /b 1
)
for %%F in ("%SCRIPT_DIR%devin\AGENTS.local.md") do set "LOCAL_BYTES=%%~zF"
echo   AGENTS.local.md  written (%LOCAL_BYTES% bytes) (local profile and personal rules)
exit /b 0

:robocopy_failed
set "RC=%errorlevel%"
set "SAY=error: robocopy failed for skill %~1 with exit code %RC%"
call :say_err
set "SAY=       Re-run it manually to see the details:"
call :say_err
set "SAY=       robocopy "%~2" "%TARGET_SKILLS%\%~1" /MIR"
call :say_err
exit /b 0

:prune_stale
set "PRUNE_NAME=%~1"
if not "%PRUNE_NAME%"=="%~nx1" exit /b 0
if "%PRUNE_NAME%"=="." exit /b 0
if "%PRUNE_NAME%"==".." exit /b 0
if not exist "%TARGET_SKILLS%\%PRUNE_NAME%\" exit /b 0
if exist "%SCRIPT_DIR%%PRUNE_NAME%\SKILL.md" exit /b 0
rmdir /s /q "%TARGET_SKILLS%\%PRUNE_NAME%"
set /a PRUNED+=1
set "SAY=    pruned stale skill: %PRUNE_NAME%"
call :say
exit /b 0
