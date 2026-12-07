@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"

echo larp - AMD 1.2.0 build setup
echo.

set "GAMEDIR=%~1"
if "%GAMEDIR%"=="" set /p "GAMEDIR=Enter the folder containing game_scarlett_master.exe: "
set "GAMEDIR=%GAMEDIR:"=%"

for %%I in ("%GAMEDIR%\game_scarlett_master.exe") do if not exist "%%~I" (
  echo ERROR: game_scarlett_master.exe not found in "%GAMEDIR%" 1>&2
  exit /b 2
)
echo Game: %GAMEDIR%
echo.

set "SEPARATE=Y"
set /p "SEPARATE=Keep this build's saves/shaders separate from other larp builds? [Y/n]: "
if /i "%SEPARATE%"=="n" set "SEPARATE=0"
if /i "%SEPARATE%"=="no" set "SEPARATE=0"
if "%SEPARATE%"=="0" (
  set "CACHE_DIR=%LOCALAPPDATA%\larp\cache-experimental"
  set "DATA_DIR=%LOCALAPPDATA%\larp\data-experimental"
) else (
  set "CACHE_DIR=%LOCALAPPDATA%\larp-120-amd\cache-experimental"
  set "DATA_DIR=%LOCALAPPDATA%\larp-120-amd\data-experimental"
)
echo Data:  %DATA_DIR%
echo Cache: %CACHE_DIR%
echo.

set "COPYDATA=0"
if "%SEPARATE%"=="0" goto :copy_done
set "COPYDATA=Y"
set /p "COPYDATA=Copy saves, storage and shader cache from the shared larp folders? [Y/n]: "
if /i "%COPYDATA%"=="n" set "COPYDATA=0"
if /i "%COPYDATA%"=="no" set "COPYDATA=0"
if "%COPYDATA%"=="0" goto :copy_done
if exist "%LOCALAPPDATA%\larp\data-experimental\" (
  echo Copying saves, storage and settings from the shared larp data folder
  xcopy /e /i /y /q "%LOCALAPPDATA%\larp\data-experimental\*" "%DATA_DIR%\" >nul
)
if exist "%LOCALAPPDATA%\larp\cache-experimental\" (
  echo Copying the shader cache from the shared larp cache folder
  xcopy /e /i /y /q "%LOCALAPPDATA%\larp\cache-experimental\*" "%CACHE_DIR%\" >nul
)
:copy_done
echo.

echo Choose how to get larp.exe:
echo   1 = use the included prebuilt executable (no Rust, SDK or dxc needed)
echo   2 = compile from source (Rust stable + VS 2022 C++ tools + Windows SDK)
set "MODE=1"
set /p "MODE=Enter 1 or 2 [1]: "
if "%MODE%"=="1" (
  set "SOURCEBUILD=0"
) else if "%MODE%"=="2" (
  set "SOURCEBUILD=1"
) else (
  echo ERROR: enter 1 for the prebuilt executable or 2 to build from source. 1>&2
  exit /b 2
)
echo.

echo Preparing bin\
if not exist "bin" mkdir bin
if not exist "bin\D3D12" mkdir "bin\D3D12"
copy /y "runtime\controls.ini" "bin\controls.ini" >nul
if "%SOURCEBUILD%"=="1" (
  where cargo >nul 2>&1
  if errorlevel 1 (
    echo ERROR: cargo not found. Install Rust stable from https://rustup.rs, or rerun setup and choose 1. 1>&2
    exit /b 2
  )
  if not exist "target\release\larp.exe" (
    echo Building larp. The first build also compiles the replacement shaders.
    cargo build --release -p larp
    if errorlevel 1 (
      echo ERROR: cargo build failed. 1>&2
      exit /b 3
    )
  )
  if not exist "target\release\larp.exe" (
    echo ERROR: build did not produce target\release\larp.exe 1>&2
    exit /b 2
  )
  copy /y "target\release\larp.exe" "bin\larp.exe" >nul
  if not exist "bin\shader-replace" (
    if exist "target\shader-replace" (
      xcopy /e /i /y /q "target\shader-replace" "bin\shader-replace" >nul
    ) else (
      echo ERROR: target\shader-replace is missing; rebuild from source. 1>&2
      exit /b 2
    )
  )
) else (
  echo The prebuilt larp.exe will be downloaded from the GitHub release
  if not exist "bin\shader-replace" (
    if exist "runtime\shader-replace" (
      xcopy /e /i /y /q "runtime\shader-replace" "bin\shader-replace" >nul
    ) else (
      echo ERROR: runtime\shader-replace is missing from this copy. 1>&2
      exit /b 2
    )
  )
)

echo Fetching D3D12, FSR, SDL3 and the prebuilt larp.exe from their official releases
set "PREBUILT="
if "%SOURCEBUILD%"=="0" set "PREBUILT=-PrebuiltUrl https://github.com/rndm-collab/larp-amd-9070/releases/download/v1.0.0/larp.exe"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0get-runtime.ps1" -OutDir "%~dp0bin" %PREBUILT%
if errorlevel 1 (
  echo ERROR: could not fetch the runtime files. Check your connection and try setup.cmd again. 1>&2
  exit /b 4
)

echo Writing Play.cmd
> "Play.cmd" (
  echo(@echo off
  echo(setlocal EnableExtensions DisableDelayedExpansion
  echo(set "LARP_GAME_DIR=%GAMEDIR%"
  echo(set "LARP_SHADER_REPLACE=%%~dp0bin\shader-replace"
  echo(set "LARP_FSR_PATH=%%~dp0bin\fsr"
  echo(set "LARP_CACHE_DIR=%CACHE_DIR%"
  echo(set "LARP_DATA_DIR=%DATA_DIR%"
  echo(set "LARP_CONTROLS=auto"
  echo(set "LARP_PROMPTS=auto"
  echo(set "LARP_FRAME_RATE=60"
  echo(set "LARP_FRAME_GENERATOR=fsr"
  echo(set "LARP_REFLEX=off"
  echo(set "LARP_ANTILAG2=1"
  echo(set "LARP_MOUSE_CAMERA=direct"
  echo(set "LARP_MOUSE_SMOOTHING=0.40"
  echo(set "LARP_AUTO_CONFIRM=0"
  echo(set "LARP_COPY_MEMO=0"
  echo(set "LARP_TEXTURE_AT_CACHE=1"
  echo("%%~dp0bin\larp.exe" run "%%LARP_GAME_DIR%%\game_scarlett_master.exe" --console series-x --execute
  echo(exit /b %%errorlevel%%
)

powershell -NoProfile -ExecutionPolicy Bypass -Command "$w=New-Object -ComObject WScript.Shell; $s=$w.CreateShortcut('%~dp0Play.lnk'); $s.TargetPath='%~dp0Play.cmd'; $s.IconLocation='%~dp0PLAY.ico,0'; $s.Description='Launch larp 1.2.0 AMD build'; $s.Save()"

echo.
echo Setup is ready.
echo Launch later with Play.cmd, or double-click Play.lnk.
set "LAUNCH=Y"
set /p "LAUNCH=Launch the game now? [Y/n]: "
if /i "%LAUNCH%"=="n" goto :done
if /i "%LAUNCH%"=="no" goto :done
echo Starting the game...
call "%~dp0Play.cmd"
:done
echo.
echo To play again: Play.cmd or Play.lnk
echo Press Enter to close this window.
pause >nul
exit /b 0
