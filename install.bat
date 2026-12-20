@echo off
setlocal DisableDelayedExpansion EnableExtensions

rem Tenacior protocols installer: copies the shared protocol into the selected
rem coding agent's global config directory.
rem Usage: install.bat [--skip <skill[,skill...]>]... <agent> [target-root]
rem   agents: devin, claude (alias: claude-code), pi, hermes, opencode, codex (alias: codex-cli), gemini (alias: gemini-cli)
rem Delayed expansion stays off so values containing ! survive assignment;
rem output that embeds paths goes through :say, which enables it locally so
rem & and friends in paths cannot break the parser.

set "SCRIPT_DIR=%~dp0"
set "AGENT_LIST=devin, claude, pi, hermes, opencode, codex, gemini"
set "AGENT="
set "TARGET_ROOT="
set "POSITIONAL_COUNT=0"
set "SKIP_LIST="
set "SKIP_DISPLAY="
set "SKIP_COUNT=0"
set "SKIP_EXTRA_ALLOWED="
set "REPO_SKILLS="
set "REPO_SKILL_KEYS="
set "AGENT_KEY="
set "BLOCK_MODE="
set "BLOCK_TARGET_NAME="
set "BLOCK_HELPER_DESC="
set "BLOCK_HELPER_HINT="
set "OVERRIDE_WARNING_AGENT="

for /d %%D in ("%SCRIPT_DIR%*") do (
  if /i not "%%~nxD"==".git" if /i not "%%~nxD"=="protocol" if exist "%%D\SKILL.md" (
    call :add_repo_skill "%%~nxD"
  )
)

:parse_args
set "RAW_ARG=%1"
if not defined RAW_ARG goto :parse_args_done
set "ARG=%~1"
if not defined ARG goto :parse_positional
if "%ARG%"=="-h" goto :parse_help
if "%ARG%"=="--help" goto :parse_help
if "%ARG%"=="--skip" goto :parse_skip
if "%ARG:~0,7%"=="--skip=" goto :parse_skip_equals
if "%ARG:~0,1%"=="-" goto :parse_dash
goto :parse_positional

:parse_help
call :usage
exit /b 0

:parse_skip
shift
if "%~1"=="" (
  set "SAY=error: --skip requires a comma-separated list of skill names, for example: --skip math,review"
  call :say_err
  exit /b 1
)
if "%~1"=="-h" goto :parse_help
if "%~1"=="--help" goto :parse_help
set "SKIP_VALUE=%~1"
shift
call :process_skip_value
if errorlevel 1 exit /b 1
goto :consume_extra_skip

:parse_skip_equals
set "SKIP_VALUE=%ARG:~7%"
if not defined SKIP_VALUE (
  set "SAY=error: --skip requires a comma-separated list of skill names, for example: --skip math,review"
  call :say_err
  exit /b 1
)
shift
call :process_skip_value
if errorlevel 1 exit /b 1

:consume_extra_skip
if not defined SKIP_EXTRA_ALLOWED goto :parse_args
set "RAW_ARG=%1"
if not defined RAW_ARG goto :parse_args
set "ARG=%~1"
if not defined ARG goto :parse_args
if "%ARG:~0,1%"=="-" goto :parse_args
set "SKIP_CANDIDATE=%ARG%"
call :is_repo_skill
if not defined IS_REPO_SKILL goto :parse_args
call :add_skip_skill
if errorlevel 1 exit /b 1
shift
goto :consume_extra_skip

:parse_dash
if "%POSITIONAL_COUNT%"=="0" (
  set "SAY=error: unknown option '%ARG%'; supported options: --skip <skill[,skill...]>, --help"
  call :say_err
  exit /b 1
)
if "%POSITIONAL_COUNT%"=="1" (
  set "SAY=error: target root '%ARG%' starts with '-', which looks like an option; pass a real directory path (or use --skip <skill[,skill...]>)"
  call :say_err
  exit /b 1
)
set /a POSITIONAL_COUNT+=1
shift
goto :parse_args

:parse_positional
if "%POSITIONAL_COUNT%"=="0" (
  set "AGENT=%ARG%"
) else if "%POSITIONAL_COUNT%"=="1" (
  set "TARGET_ROOT=%ARG%"
)
set /a POSITIONAL_COUNT+=1
shift
goto :parse_args

:parse_args_done
if %POSITIONAL_COUNT%==0 (
  set "SAY=error: no agent specified; choose one of: %AGENT_LIST%"
  call :say_err
  call :usage
  exit /b 1
)
if %POSITIONAL_COUNT% GTR 2 (
  set "SAY=error: too many arguments; this installer takes at most two: an agent and an optional target root"
  call :say_err
  if %SKIP_COUNT% GTR 0 (
    set "SAY=       If you passed a comma-separated --skip list, check the skill names or quote the list on Windows."
    call :say_err
  )
  call :usage
  exit /b 1
)
if not defined AGENT (
  set "SAY=error: agent is empty; choose one of: %AGENT_LIST%"
  call :say_err
  call :usage
  exit /b 1
)

if /i "%AGENT%"=="devin" goto :agent_devin
if /i "%AGENT%"=="claude" goto :agent_claude
if /i "%AGENT%"=="claude-code" goto :agent_claude
if /i "%AGENT%"=="pi" goto :agent_pi
if /i "%AGENT%"=="hermes" goto :agent_hermes
if /i "%AGENT%"=="opencode" goto :agent_opencode
if /i "%AGENT%"=="codex" goto :agent_codex
if /i "%AGENT%"=="codex-cli" goto :agent_codex
if /i "%AGENT%"=="gemini" goto :agent_gemini
if /i "%AGENT%"=="gemini-cli" goto :agent_gemini
set "SAY=error: unknown agent '%AGENT%'; choose one of: %AGENT_LIST%"
call :say_err
call :usage
exit /b 1

:agent_devin
set "AGENT_KEY=devin"
set "AGENT_LABEL=Devin"
set "NEEDS_CLAUDE_SHIM=0"
set "PI_APPEND_PROFILE=0"
goto :agent_ready

:agent_claude
set "AGENT_KEY=claude"
set "AGENT_LABEL=Claude Code"
set "NEEDS_CLAUDE_SHIM=1"
set "PI_APPEND_PROFILE=0"
goto :agent_ready

:agent_pi
set "AGENT_KEY=pi"
set "AGENT_LABEL=Pi"
set "NEEDS_CLAUDE_SHIM=0"
set "PI_APPEND_PROFILE=1"
set "OVERRIDE_WARNING_AGENT=Pi"
goto :agent_ready

:agent_hermes
set "AGENT_KEY=hermes"
set "AGENT_LABEL=Hermes"
set "NEEDS_CLAUDE_SHIM=0"
set "PI_APPEND_PROFILE=0"
set "BLOCK_MODE=hermes"
set "BLOCK_TARGET_NAME=SOUL.md"
set "BLOCK_HELPER_DESC=Hermes SOUL.md block"
set "BLOCK_HELPER_HINT=Hermes on Windows requires PowerShell; install or enable it, then re-run the installer."
goto :agent_ready

:agent_opencode
set "AGENT_KEY=opencode"
set "AGENT_LABEL=OpenCode"
set "NEEDS_CLAUDE_SHIM=0"
set "PI_APPEND_PROFILE=0"
set "BLOCK_MODE=opencode"
set "BLOCK_TARGET_NAME=AGENTS.md"
set "BLOCK_HELPER_DESC=OpenCode AGENTS.md blocks"
set "BLOCK_HELPER_HINT=OpenCode on Windows requires PowerShell; install or enable it, then re-run the installer."
goto :agent_ready

:agent_codex
set "AGENT_KEY=codex"
set "AGENT_LABEL=Codex CLI"
set "NEEDS_CLAUDE_SHIM=0"
set "PI_APPEND_PROFILE=0"
set "BLOCK_MODE=codex"
set "BLOCK_TARGET_NAME=AGENTS.md"
set "BLOCK_HELPER_DESC=Codex AGENTS.md blocks"
set "BLOCK_HELPER_HINT=Codex on Windows requires PowerShell; install or enable it, then re-run the installer."
set "OVERRIDE_WARNING_AGENT=Codex"
goto :agent_ready

:agent_gemini
set "AGENT_KEY=gemini"
set "AGENT_LABEL=Gemini CLI"
set "NEEDS_CLAUDE_SHIM=0"
set "PI_APPEND_PROFILE=0"
set "BLOCK_MODE=gemini"
set "BLOCK_TARGET_NAME=GEMINI.md"
set "BLOCK_HELPER_DESC=Gemini CLI GEMINI.md blocks"
set "BLOCK_HELPER_HINT=Gemini CLI on Windows requires PowerShell; install or enable it, then re-run the installer."
goto :agent_ready

:agent_ready
if defined TARGET_ROOT goto :target_ready
if %POSITIONAL_COUNT%==2 (
  set "SAY=error: target root is empty; pass a directory after the agent, or leave it off to use the default for %AGENT_LABEL%"
  call :say_err
  exit /b 1
)
call :resolve_default_target || exit /b 1

:target_ready
if "%TARGET_ROOT:~-1%"=="\" set "TARGET_ROOT=%TARGET_ROOT:~0,-1%"
if not defined TARGET_ROOT (
  set "SAY=error: refusing to use the filesystem root as the target root; pass a real directory like C:\Users\you\.claude, C:\Users\you\.pi\agent, C:\Users\you\.config\opencode, C:\Users\you\.codex, or C:\Users\you\.gemini"
  call :say_err
  exit /b 1
)
if "%TARGET_ROOT%"=="\" (
  set "SAY=error: refusing to use the filesystem root as the target root; pass a real directory like C:\Users\you\.claude, C:\Users\you\.pi\agent, C:\Users\you\.config\opencode, C:\Users\you\.codex, or C:\Users\you\.gemini"
  call :say_err
  exit /b 1
)
if "%TARGET_ROOT:~-1%"==":" (
  set "SAY=error: refusing to use a drive root as the target root; pass a real directory like C:\Users\you\.claude, C:\Users\you\.pi\agent, C:\Users\you\.config\opencode, C:\Users\you\.codex, or C:\Users\you\.gemini"
  call :say_err
  exit /b 1
)

if "%BLOCK_MODE%"=="codex" goto :resolve_skills_codex
set "TARGET_SKILLS=%TARGET_ROOT%\skills"
goto :skills_ready

:resolve_skills_codex
if not defined USERPROFILE (
  set "SAY=error: USERPROFILE is not set, so the Codex skills directory cannot be resolved."
  call :say_err
  set "SAY=       Codex reads user skills from %%USERPROFILE%%\.agents\skills, independent of CODEX_HOME and the target root."
  call :say_err
  exit /b 1
)
set "TARGET_SKILLS=%USERPROFILE%\.agents\skills"

:skills_ready
set "AGENTS_SRC=%SCRIPT_DIR%protocol\AGENTS.md"
if not exist "%AGENTS_SRC%" (
  set "SAY=error: source file not found: %AGENTS_SRC%"
  call :say_err
  set "SAY=       The repo must contain protocol\AGENTS.md; re-clone the repo or restore the file."
  call :say_err
  exit /b 1
)

echo Tenacior protocols installer
set "SAY=  agent:  %AGENT_LABEL%"
call :say
set "SAY=  repo:   %SCRIPT_DIR%"
call :say
set "SAY=  target: %TARGET_ROOT%"
call :say
if not "%TARGET_SKILLS%"=="%TARGET_ROOT%\skills" (
  set "SAY=  skills: %TARGET_SKILLS%"
  call :say
)
echo.

call :ensure_dir "%TARGET_ROOT%" || exit /b 1
if defined BLOCK_MODE goto :install_block_mode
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
if "%NEEDS_CLAUDE_SHIM%"=="1" (
  call :install_claude_shim || exit /b 1
)
goto :skills_setup

:install_block_mode
set "BLOCK_TARGET_FILE=%TARGET_ROOT%\%BLOCK_TARGET_NAME%"
call :install_blocks || exit /b 1
if defined OVERRIDE_WARNING_AGENT call :warn_override %OVERRIDE_WARNING_AGENT%
goto :skills_setup

:skills_setup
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
  if /i not "%%~nxD"==".git" if /i not "%%~nxD"=="protocol" if exist "%%D\SKILL.md" (
    set /a TOTAL+=1
    set "CHECK_NAME=%%~nxD"
    call :check_skipped_skill
    if not defined IS_SKIPPED (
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
)

if exist "%MANIFEST%\" goto :manifest_write_error
if exist "%MANIFEST%" dir /a:r "%MANIFEST%" >nul 2>nul
if exist "%MANIFEST%" if not errorlevel 1 goto :manifest_write_error
rem Reset errorlevel so a failed manifest redirect is distinguishable from earlier robocopy codes.
cmd /c exit /b 0
(for /d %%D in ("%SCRIPT_DIR%*") do (
  if /i not "%%~nxD"==".git" if /i not "%%~nxD"=="protocol" if exist "%%D\SKILL.md" (
    set "CHECK_NAME=%%~nxD"
    call :check_skipped_skill
    if not defined IS_SKIPPED echo %%~nxD
  )
)) > "%MANIFEST%"
if errorlevel 1 goto :manifest_write_error
if not exist "%MANIFEST%" goto :manifest_write_error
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
  if %SKIP_COUNT% GTR 0 (
    echo   skills     %TOTAL% in repo: %INSTALLED% installed, %UPDATED% updated, %PRUNED% pruned, %SKIP_COUNT% skipped
  ) else (
    echo   skills     %TOTAL% in repo: %INSTALLED% installed, %UPDATED% updated, %PRUNED% pruned
  )
)
if %SKIP_COUNT% GTR 0 (
  set "SAY=             skipped: %SKIP_DISPLAY%"
  call :say
)

endlocal
exit /b 0

:manifest_write_error
set "SAY=error: could not write manifest file: %MANIFEST%"
call :say_err
set "SAY=       Check permissions on %TARGET_SKILLS%."
call :say_err
exit /b 1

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

:usage
echo Usage: install.bat [--skip ^<skill[,skill...]^>]... ^<agent^> [target-root]
echo.
echo Install the Tenacior protocols into a coding agent's global config.
echo.
echo Agents:
echo   devin    Devin CLI; default %%APPDATA%%\devin
echo   claude   Claude Code; default %%USERPROFILE%%\.claude, or %%CLAUDE_CONFIG_DIR%% when set; alias claude-code
echo   pi       Pi coding agent; default %%USERPROFILE%%\.pi\agent, or %%PI_CODING_AGENT_DIR%% when set
echo   hermes   Hermes Agent; default %%LOCALAPPDATA%%\hermes, or %%HERMES_HOME%% when set
echo   opencode OpenCode; default %%USERPROFILE%%\.config\opencode, or %%OPENCODE_CONFIG_DIR%% / %%XDG_CONFIG_HOME%%\opencode when set
echo   codex    Codex CLI; default %%USERPROFILE%%\.codex, or %%CODEX_HOME%% when set; skills in %%USERPROFILE%%\.agents\skills; alias codex-cli
echo   gemini   Gemini CLI; default %%USERPROFILE%%\.gemini, or %%GEMINI_CLI_HOME%%\.gemini when set; alias gemini-cli
echo.
echo Arguments:
echo   agent        Which agent to install for.
echo   target-root  Optional override for the agent's global config directory.
echo.
echo Options:
echo   --skip ^<skill[,skill...]^>  Skip installing specific skills; repeatable.
echo                              A Tenacior-managed copy at the target is removed;
echo                              user-owned skills are left untouched. The tenacior
echo                              skill cannot be skipped.
echo   -h, --help                 Show this help.
echo.
echo Examples:
echo   install.bat devin
echo   install.bat claude
echo   install.bat pi
echo   install.bat hermes
echo   install.bat opencode
echo   install.bat codex
echo   install.bat gemini
echo   install.bat claude C:\Users\you\.claude
echo   install.bat devin --skip math,review
exit /b 0

:add_repo_skill
if defined REPO_SKILLS (
  set "REPO_SKILLS=%REPO_SKILLS%, %~1"
  set "REPO_SKILL_KEYS=%REPO_SKILL_KEYS%%~1,"
) else (
  set "REPO_SKILLS=%~1"
  set "REPO_SKILL_KEYS=,%~1,"
)
exit /b 0

:trim_whitespace
:trim_whitespace_lead
if not defined SKIP_TRIMMED exit /b 0
if "%SKIP_TRIMMED:~0,1%"==" " (
  set "SKIP_TRIMMED=%SKIP_TRIMMED:~1%"
  goto :trim_whitespace_lead
)
:trim_whitespace_trail
if "%SKIP_TRIMMED:~-1%"==" " (
  set "SKIP_TRIMMED=%SKIP_TRIMMED:~0,-1%"
  goto :trim_whitespace_trail
)
exit /b 0

:process_skip_value
set "SKIP_REST=%SKIP_VALUE%"
set "SKIP_FOUND=0"
set "SKIP_EXTRA_ALLOWED="
if "%SKIP_VALUE%"=="%SKIP_VALUE:,=%" set "SKIP_EXTRA_ALLOWED=1"
:skip_value_loop
if not defined SKIP_REST goto :skip_value_done
if "%SKIP_REST:~0,1%"=="," (
  set "SKIP_REST=%SKIP_REST:~1%"
  goto :skip_value_loop
)
set "SKIP_TOKEN="
set "SKIP_NEXT="
for /f "tokens=1* delims=," %%A in ("%SKIP_REST%") do (
  set "SKIP_TOKEN=%%A"
  set "SKIP_NEXT=%%B"
)
if not defined SKIP_TOKEN goto :skip_value_advance
set "SKIP_TRIMMED=%SKIP_TOKEN%"
call :trim_whitespace
if defined SKIP_TRIMMED (
  set "SKIP_CANDIDATE=%SKIP_TRIMMED%"
  call :add_skip_skill
  if errorlevel 1 exit /b 1
  set "SKIP_FOUND=1"
)
:skip_value_advance
set "SKIP_REST=%SKIP_NEXT%"
if defined SKIP_REST goto :skip_value_loop
:skip_value_done
if "%SKIP_FOUND%"=="0" (
  set "SAY=error: --skip requires a comma-separated list of skill names, for example: --skip math,review"
  call :say_err
  exit /b 1
)
exit /b 0

:is_repo_skill
set "IS_REPO_SKILL="
if not defined SKIP_CANDIDATE exit /b 0
set "SKIP_PROBE=%SKIP_CANDIDATE:\=%"
if not "%SKIP_PROBE%"=="%SKIP_CANDIDATE%" exit /b 0
set "SKIP_PROBE=%SKIP_CANDIDATE:/=%"
if not "%SKIP_PROBE%"=="%SKIP_CANDIDATE%" exit /b 0
if "%SKIP_CANDIDATE%"=="." exit /b 0
if "%SKIP_CANDIDATE%"==".." exit /b 0
if not defined REPO_SKILL_KEYS exit /b 0
call set "SKIP_PROBE=%%REPO_SKILL_KEYS:,%SKIP_CANDIDATE%,=%%"
if /i not "%SKIP_PROBE%"=="%REPO_SKILL_KEYS%" set "IS_REPO_SKILL=1"
exit /b 0

:add_skip_skill
if not defined SKIP_CANDIDATE exit /b 0
if /i "%SKIP_CANDIDATE%"=="tenacior" (
  set "SAY=error: the 'tenacior' skill cannot be skipped; it is required for the pack to function"
  call :say_err
  set "SAY=       remove 'tenacior' from --skip and re-run the installer"
  call :say_err
  exit /b 1
)
call :is_repo_skill
if not defined IS_REPO_SKILL goto :skip_unknown
if not defined SKIP_LIST goto :add_skip_first
call set "SKIP_PROBE=%%SKIP_LIST:,%SKIP_CANDIDATE%,=%%"
if /i not "%SKIP_PROBE%"=="%SKIP_LIST%" exit /b 0
set "SKIP_LIST=%SKIP_LIST%%SKIP_CANDIDATE%,"
goto :add_skip_display
:add_skip_first
set "SKIP_LIST=,%SKIP_CANDIDATE%,"
:add_skip_display
if not defined SKIP_DISPLAY goto :add_skip_display_first
set "SKIP_DISPLAY=%SKIP_DISPLAY%, %SKIP_CANDIDATE%"
goto :add_skip_done
:add_skip_display_first
set "SKIP_DISPLAY=%SKIP_CANDIDATE%"
:add_skip_done
set /a SKIP_COUNT+=1
exit /b 0

:skip_unknown
set "SAY=error: unknown skill '%SKIP_CANDIDATE%' in --skip"
call :say_err
if defined REPO_SKILLS (
  set "SAY=       available skills: %REPO_SKILLS%"
) else (
  set "SAY=       available skills: none found in the repo"
)
call :say_err
set "SAY=       check the spelling, or run install.bat --help for usage"
call :say_err
exit /b 1

:check_skipped_skill
set "IS_SKIPPED="
if not defined SKIP_LIST exit /b 0
call set "SKIP_CHECK=%%SKIP_LIST:,%CHECK_NAME%,=%%"
if /i not "%SKIP_CHECK%"=="%SKIP_LIST%" set "IS_SKIPPED=1"
exit /b 0

:resolve_default_target
if /i "%AGENT_KEY%"=="devin" goto :resolve_devin_target
if /i "%AGENT_KEY%"=="claude" goto :resolve_claude_target
if /i "%AGENT_KEY%"=="pi" goto :resolve_pi_target
if /i "%AGENT_KEY%"=="hermes" goto :resolve_hermes_target
if /i "%AGENT_KEY%"=="opencode" goto :resolve_opencode_target
if /i "%AGENT_KEY%"=="codex" goto :resolve_codex_target
if /i "%AGENT_KEY%"=="gemini" goto :resolve_gemini_target
set "SAY=error: unknown agent '%AGENT%'; choose one of: %AGENT_LIST%"
call :say_err
exit /b 1

:resolve_devin_target
if not defined APPDATA (
  set "SAY=error: APPDATA is not set, so the default Devin config directory cannot be resolved."
  call :say_err
  set "SAY=       Pass the target root after the agent, e.g.: install.bat devin C:\Users\you\AppData\Roaming\devin"
  call :say_err
  exit /b 1
)
set "TARGET_ROOT=%APPDATA%\devin"
exit /b 0

:resolve_pi_target
if not defined PI_CODING_AGENT_DIR goto :resolve_pi_default
set "PI_AGENT_DIR=%PI_CODING_AGENT_DIR%"
if not "%PI_CODING_AGENT_DIR:~0,1%"=="~" goto :resolve_pi_env_done
if not defined USERPROFILE (
  set "SAY=error: PI_CODING_AGENT_DIR starts with '~' but USERPROFILE is not set, so the default Pi config directory cannot be resolved."
  call :say_err
  set "SAY=       Pass the target root after the agent, e.g.: install.bat pi C:\Users\you\.pi\agent"
  call :say_err
  exit /b 1
)
set "PI_AGENT_DIR=%USERPROFILE%%PI_CODING_AGENT_DIR:~1%"
set "PI_AGENT_DIR=%PI_AGENT_DIR:/=\%"
:resolve_pi_env_done
set "TARGET_ROOT=%PI_AGENT_DIR%"
exit /b 0

:resolve_pi_default
if not defined USERPROFILE (
  set "SAY=error: neither PI_CODING_AGENT_DIR nor USERPROFILE is set, so the default Pi config directory cannot be resolved."
  call :say_err
  set "SAY=       Pass the target root after the agent, e.g.: install.bat pi C:\Users\you\.pi\agent"
  call :say_err
  exit /b 1
)
set "TARGET_ROOT=%USERPROFILE%\.pi\agent"
exit /b 0

:resolve_hermes_target
if defined HERMES_HOME goto :resolve_hermes_env
if defined LOCALAPPDATA goto :resolve_hermes_localappdata
if defined USERPROFILE goto :resolve_hermes_userprofile
set "SAY=error: neither HERMES_HOME, LOCALAPPDATA, nor USERPROFILE is set, so the default Hermes home cannot be resolved."
call :say_err
set "SAY=       Pass the target root after the agent, e.g.: install.bat hermes C:\Users\you\.hermes"
call :say_err
exit /b 1

:resolve_hermes_localappdata
set "TARGET_ROOT=%LOCALAPPDATA%\hermes"
exit /b 0

:resolve_hermes_userprofile
set "TARGET_ROOT=%USERPROFILE%\AppData\Local\hermes"
exit /b 0

:resolve_hermes_env
set "HERMES_AGENT_DIR=%HERMES_HOME%"
if not "%HERMES_HOME:~0,1%"=="~" goto :resolve_hermes_env_done
if "%HERMES_HOME%"=="~" goto :resolve_hermes_tilde_check
if "%HERMES_HOME:~1,1%"=="/" goto :resolve_hermes_tilde_check
if "%HERMES_HOME:~1,1%"=="\" goto :resolve_hermes_tilde_check
goto :resolve_hermes_env_done

:resolve_hermes_tilde_check
if defined USERPROFILE goto :resolve_hermes_tilde
set "SAY=error: HERMES_HOME starts with '~' but USERPROFILE is not set, so the Hermes home cannot be resolved."
call :say_err
set "SAY=       Pass the target root after the agent, e.g.: install.bat hermes C:\Users\you\.hermes"
call :say_err
exit /b 1

:resolve_hermes_tilde
set "HERMES_AGENT_DIR=%USERPROFILE%%HERMES_HOME:~1%"
set "HERMES_AGENT_DIR=%HERMES_AGENT_DIR:/=\%"
:resolve_hermes_env_done
set "TARGET_ROOT=%HERMES_AGENT_DIR%"
exit /b 0

:resolve_opencode_target
if defined OPENCODE_CONFIG_DIR goto :resolve_opencode_config_dir
if defined XDG_CONFIG_HOME goto :resolve_opencode_xdg_dir
if not defined USERPROFILE (
  set "SAY=error: neither OPENCODE_CONFIG_DIR, XDG_CONFIG_HOME, nor USERPROFILE is set, so the default OpenCode config directory cannot be resolved."
  call :say_err
  set "SAY=       Pass the target root after the agent, e.g.: install.bat opencode C:\Users\you\.config\opencode"
  call :say_err
  exit /b 1
)
set "TARGET_ROOT=%USERPROFILE%\.config\opencode"
exit /b 0

:resolve_opencode_config_dir
set "TRIM_VALUE=%OPENCODE_CONFIG_DIR%"
set "TRIM_VALUE=%TRIM_VALUE:/=\%"
call :trim_trailing_backslashes
set "TARGET_ROOT=%TRIM_VALUE%"
exit /b 0

:resolve_opencode_xdg_dir
set "TRIM_VALUE=%XDG_CONFIG_HOME%"
set "TRIM_VALUE=%TRIM_VALUE:/=\%"
call :trim_trailing_backslashes
if not defined TRIM_VALUE (
  set "TARGET_ROOT=\opencode"
) else (
  set "TARGET_ROOT=%TRIM_VALUE%\opencode"
)
exit /b 0

:resolve_codex_target
if defined CODEX_HOME goto :resolve_codex_env
if not defined USERPROFILE (
  set "SAY=error: neither CODEX_HOME nor USERPROFILE is set, so the default Codex config directory cannot be resolved."
  call :say_err
  set "SAY=       Pass the target root after the agent, e.g.: install.bat codex C:\Users\you\.codex"
  call :say_err
  exit /b 1
)
set "TARGET_ROOT=%USERPROFILE%\.codex"
exit /b 0

:resolve_codex_env
set "TRIM_VALUE=%CODEX_HOME%"
set "TRIM_VALUE=%TRIM_VALUE:/=\%"
call :trim_trailing_backslashes
set "TARGET_ROOT=%TRIM_VALUE%"
exit /b 0

:resolve_gemini_target
if defined GEMINI_CLI_HOME goto :resolve_gemini_env
if not defined USERPROFILE (
  set "SAY=error: neither GEMINI_CLI_HOME nor USERPROFILE is set, so the default Gemini CLI config directory cannot be resolved."
  call :say_err
  set "SAY=       Pass the target root after the agent, e.g.: install.bat gemini C:\Users\you\.gemini"
  call :say_err
  exit /b 1
)
set "TARGET_ROOT=%USERPROFILE%\.gemini"
exit /b 0

:resolve_gemini_env
set "TRIM_VALUE=%GEMINI_CLI_HOME%"
set "TRIM_VALUE=%TRIM_VALUE:/=\%"
call :trim_trailing_backslashes
if not defined TRIM_VALUE (
  set "TARGET_ROOT=\.gemini"
) else (
  set "TARGET_ROOT=%TRIM_VALUE%\.gemini"
)
exit /b 0

:resolve_claude_target
if defined CLAUDE_CONFIG_DIR goto :resolve_claude_config_dir
if not defined USERPROFILE (
  set "SAY=error: neither CLAUDE_CONFIG_DIR nor USERPROFILE is set, so the default Claude Code config directory cannot be resolved."
  call :say_err
  set "SAY=       Pass the target root after the agent, e.g.: install.bat claude C:\Users\you\.claude"
  call :say_err
  exit /b 1
)
set "TARGET_ROOT=%USERPROFILE%\.claude"
exit /b 0

:resolve_claude_config_dir
set "TARGET_ROOT=%CLAUDE_CONFIG_DIR%"
exit /b 0

:trim_trailing_backslashes
if not defined TRIM_VALUE goto :eof
if "%TRIM_VALUE:~-1%"=="\" (
  set "TRIM_VALUE=%TRIM_VALUE:~0,-1%"
  goto :trim_trailing_backslashes
)
goto :eof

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
if "%PI_APPEND_PROFILE%"=="1" goto :install_pi_local
if not exist "%SCRIPT_DIR%protocol\AGENTS.local.md" (
  echo   AGENTS.local.md  not present in repo; any existing local profile at the target is left untouched
  exit /b 0
)
copy /Y "%SCRIPT_DIR%protocol\AGENTS.local.md" "%TARGET_ROOT%\AGENTS.local.md" >nul
if errorlevel 1 (
  set "SAY=error: could not write %TARGET_ROOT%\AGENTS.local.md"
  call :say_err
  set "SAY=       The target may be read-only, or a directory exists at that path."
  call :say_err
  exit /b 1
)
for %%F in ("%SCRIPT_DIR%protocol\AGENTS.local.md") do set "LOCAL_BYTES=%%~zF"
echo   AGENTS.local.md  written (%LOCAL_BYTES% bytes) (local profile and personal rules)
exit /b 0

:install_pi_local
call :warn_override %OVERRIDE_WARNING_AGENT%
if not exist "%SCRIPT_DIR%protocol\AGENTS.local.md" (
  echo   AGENTS.local.md  not present in repo; any existing APPEND_SYSTEM.md at the target is left untouched
  exit /b 0
)
if exist "%TARGET_ROOT%\APPEND_SYSTEM.md\" (
  set "SAY=warning: %TARGET_ROOT%\APPEND_SYSTEM.md is a directory; the local profile was not installed"
  call :say_err
  exit /b 0
)
if exist "%TARGET_ROOT%\APPEND_SYSTEM.md" (
  findstr /b /c:"<!-- Managed by the Tenacior installer. Edit protocol/AGENTS.local.md instead. -->" "%TARGET_ROOT%\APPEND_SYSTEM.md" >nul
  if errorlevel 2 (
    set "SAY=error: could not read %TARGET_ROOT%\APPEND_SYSTEM.md"
    call :say_err
    set "SAY=       Check permissions on that file."
    call :say_err
    exit /b 1
  )
  if errorlevel 1 (
    set "SAY=warning: %TARGET_ROOT%\APPEND_SYSTEM.md already exists and is not managed by Tenacior; the local profile was not installed"
    call :say_err
    set "SAY=         Move your existing content into protocol\AGENTS.local.md, or merge the local profile manually."
    call :say_err
    exit /b 0
  )
)
>"%TARGET_ROOT%\APPEND_SYSTEM.md" echo ^<!-- Managed by the Tenacior installer. Edit protocol/AGENTS.local.md instead. --^>
if errorlevel 1 (
  set "SAY=error: could not write %TARGET_ROOT%\APPEND_SYSTEM.md"
  call :say_err
  set "SAY=       Check permissions on %TARGET_ROOT%."
  call :say_err
  exit /b 1
)
type "%SCRIPT_DIR%protocol\AGENTS.local.md" >> "%TARGET_ROOT%\APPEND_SYSTEM.md"
if errorlevel 1 (
  set "SAY=error: could not write %TARGET_ROOT%\APPEND_SYSTEM.md"
  call :say_err
  set "SAY=       Check permissions on %TARGET_ROOT%."
  call :say_err
  exit /b 1
)
for %%F in ("%TARGET_ROOT%\APPEND_SYSTEM.md") do set "APPEND_BYTES=%%~zF"
echo   APPEND_SYSTEM.md  written (local profile, %APPEND_BYTES% bytes)
exit /b 0

:warn_override
if exist "%TARGET_ROOT%\AGENTS.override.md" if not exist "%TARGET_ROOT%\AGENTS.override.md\" (
  set "SAY=warning: %TARGET_ROOT%\AGENTS.override.md exists; %~1 reads it instead of AGENTS.md in that directory"
  call :say_err
)
exit /b 0

:install_blocks
call :check_block_helper || exit /b 1
set "TENACIOR_BLOCK_MODE=%BLOCK_MODE%"
set "TENACIOR_BLOCK_TARGET=%BLOCK_TARGET_FILE%"
set "TENACIOR_AGENTS_SRC=%AGENTS_SRC%"
set "TENACIOR_LOCAL_SRC=%SCRIPT_DIR%protocol\AGENTS.local.md"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%install-blocks.ps1"
if not errorlevel 1 exit /b 0
set "SAY=error: could not install the Tenacior protocol into %BLOCK_TARGET_FILE%"
call :say_err
exit /b 1

:check_block_helper
if exist "%SCRIPT_DIR%install-blocks.ps1" goto :block_helper_found
set "SAY=error: installer helper not found: %SCRIPT_DIR%install-blocks.ps1"
call :say_err
set "SAY=       Re-clone the repo or restore the file, then re-run the installer."
call :say_err
exit /b 1

:block_helper_found
where powershell.exe >nul 2>nul
if not errorlevel 1 exit /b 0
set "SAY=error: Windows PowerShell is required to manage the %BLOCK_HELPER_DESC%, but powershell.exe was not found"
call :say_err
set "SAY=       %BLOCK_HELPER_HINT%"
call :say_err
exit /b 1

:install_claude_shim
set "CLAUDE_MD=%TARGET_ROOT%\CLAUDE.md"
if exist "%CLAUDE_MD%\" (
  set "SAY=error: could not write %CLAUDE_MD%"
  call :say_err
  set "SAY=       A directory exists at that path; move it or choose another target."
  call :say_err
  exit /b 1
)
if not exist "%CLAUDE_MD%" goto :claude_shim_new
set /a CLAUDE_START_COUNT=0
set "CLAUDE_START_LINE="
for /f "delims=:" %%L in ('findstr /n /c:"<!-- tenacior:start -->" "%CLAUDE_MD%"') do (
  set /a CLAUDE_START_COUNT+=1
  if not defined CLAUDE_START_LINE set "CLAUDE_START_LINE=%%L"
)
set /a CLAUDE_END_COUNT=0
set "CLAUDE_END_LINE="
for /f "delims=:" %%L in ('findstr /n /c:"<!-- tenacior:end -->" "%CLAUDE_MD%"') do (
  set /a CLAUDE_END_COUNT+=1
  if not defined CLAUDE_END_LINE set "CLAUDE_END_LINE=%%L"
)
if %CLAUDE_START_COUNT% GTR 1 goto :claude_shim_multiple
if %CLAUDE_END_COUNT% GTR 1 goto :claude_shim_multiple
if %CLAUDE_START_COUNT%==1 if %CLAUDE_END_COUNT%==0 goto :claude_shim_orphan_start
if %CLAUDE_END_COUNT%==1 if %CLAUDE_START_COUNT%==0 goto :claude_shim_orphan_end
if %CLAUDE_START_COUNT%==0 goto :claude_shim_append
if %CLAUDE_END_LINE% LSS %CLAUDE_START_LINE% goto :claude_shim_end_before_start
findstr /x /c:"<!-- tenacior:start -->" "%CLAUDE_MD%" >nul 2>nul
if errorlevel 1 goto :claude_shim_start_inline
findstr /x /c:"<!-- tenacior:end -->" "%CLAUDE_MD%" >nul 2>nul
if errorlevel 1 goto :claude_shim_end_inline
echo   CLAUDE.md  import block already present
exit /b 0

:claude_shim_append
>>"%CLAUDE_MD%" echo.
>>"%CLAUDE_MD%" echo ^<!-- tenacior:start --^>
>>"%CLAUDE_MD%" echo @AGENTS.md
>>"%CLAUDE_MD%" echo @AGENTS.local.md
>>"%CLAUDE_MD%" echo ^<!-- tenacior:end --^>
findstr /c:"<!-- tenacior:end -->" "%CLAUDE_MD%" >nul
if errorlevel 1 (
  set "SAY=error: could not write %CLAUDE_MD%"
  call :say_err
  set "SAY=       The target may be read-only, or the disk may be full."
  call :say_err
  exit /b 1
)
echo   CLAUDE.md  import block added ^(@AGENTS.md, @AGENTS.local.md^)
exit /b 0

:claude_shim_new
>"%CLAUDE_MD%" echo ^<!-- tenacior:start --^>
>>"%CLAUDE_MD%" echo @AGENTS.md
>>"%CLAUDE_MD%" echo @AGENTS.local.md
>>"%CLAUDE_MD%" echo ^<!-- tenacior:end --^>
findstr /c:"<!-- tenacior:end -->" "%CLAUDE_MD%" >nul
if errorlevel 1 (
  set "SAY=error: could not write %CLAUDE_MD%"
  call :say_err
  set "SAY=       Check permissions on %TARGET_ROOT%."
  call :say_err
  exit /b 1
)
echo   CLAUDE.md  import block added ^(@AGENTS.md, @AGENTS.local.md^)
exit /b 0

:claude_shim_multiple
set "CLAUDE_ERROR=has multiple Tenacior protocol markers"
set "CLAUDE_HINT=Keep one block and re-run the installer."
goto :claude_shim_error

:claude_shim_orphan_start
set "CLAUDE_ERROR=has a Tenacior protocol start marker but no end marker"
set "CLAUDE_HINT=Fix or remove the block and re-run the installer."
goto :claude_shim_error

:claude_shim_orphan_end
set "CLAUDE_ERROR=has a Tenacior protocol end marker but no start marker"
set "CLAUDE_HINT=Fix or remove the block and re-run the installer."
goto :claude_shim_error

:claude_shim_end_before_start
set "CLAUDE_ERROR=has a Tenacior protocol end marker before the start marker"
set "CLAUDE_HINT=Fix or remove the block and re-run the installer."
goto :claude_shim_error

:claude_shim_start_inline
set "CLAUDE_ERROR=has a Tenacior protocol start marker that is not on its own line"
set "CLAUDE_HINT=Fix the block and re-run the installer."
goto :claude_shim_error

:claude_shim_end_inline
set "CLAUDE_ERROR=has a Tenacior protocol end marker that is not on its own line"
set "CLAUDE_HINT=Fix the block and re-run the installer."
goto :claude_shim_error

:claude_shim_error
set "SAY=error: %CLAUDE_MD% %CLAUDE_ERROR%"
call :say_err
set "SAY=       %CLAUDE_HINT%"
call :say_err
exit /b 1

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
set "CHECK_NAME=%PRUNE_NAME%"
call :check_skipped_skill
if defined IS_SKIPPED (
  if exist "%TARGET_SKILLS%\%PRUNE_NAME%\" rmdir /s /q "%TARGET_SKILLS%\%PRUNE_NAME%"
  exit /b 0
)
if not exist "%TARGET_SKILLS%\%PRUNE_NAME%\" exit /b 0
if exist "%SCRIPT_DIR%%PRUNE_NAME%\SKILL.md" exit /b 0
rmdir /s /q "%TARGET_SKILLS%\%PRUNE_NAME%"
set /a PRUNED+=1
set "SAY=    pruned stale skill: %PRUNE_NAME%"
call :say
exit /b 0
