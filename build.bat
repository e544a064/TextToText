@echo off
setlocal EnableExtensions
cd /d "%~dp0"

set "FORCE="
set "PROFILE=release"

:parse_args
if "%~1"=="" goto args_done
if /I "%~1"=="msvc" (
	set "FORCE=msvc"
	shift
	goto parse_args
)
if /I "%~1"=="gnu" (
	set "FORCE=gnu"
	shift
	goto parse_args
)
if /I "%~1"=="release" (
	set "PROFILE=release"
	shift
	goto parse_args
)
if /I "%~1"=="debug" (
	set "PROFILE=debug"
	shift
	goto parse_args
)
if /I "%~1"=="--release" (
	set "PROFILE=release"
	shift
	goto parse_args
)
if /I "%~1"=="--debug" (
	set "PROFILE=debug"
	shift
	goto parse_args
)
if /I "%~1"=="-r" (
	set "PROFILE=release"
	shift
	goto parse_args
)
if /I "%~1"=="-h" goto usage
if /I "%~1"=="--help" goto usage
if /I "%~1"=="help" goto usage
echo Unknown argument: %~1
echo.
goto usage

:args_done
call :detect_msvc
cd /d "%~dp0"
call :detect_gnu

if /I "%FORCE%"=="msvc" goto use_msvc
if /I "%FORCE%"=="gnu" goto use_gnu
if defined MSVC_OK goto use_msvc
if defined GNU_OK goto use_gnu
goto no_toolchain

:use_msvc
if not defined MSVC_OK goto no_msvc
set "TOOLCHAIN=msvc"
goto build

:use_gnu
if not defined GNU_OK goto no_gnu
set "TOOLCHAIN=gnu"
goto build

:build
set "CARGO_BUILD=build"
if /I "%PROFILE%"=="release" set "CARGO_BUILD=build --release"

if /I "%TOOLCHAIN%"=="msvc" goto build_msvc
goto build_gnu

:build_msvc
echo Using MSVC toolchain.
if defined CARGO_TARGET_DIR (
	set "OUT_ROOT=%CARGO_TARGET_DIR%"
) else (
	set "OUT_ROOT=target"
)
cargo %CARGO_BUILD%
if errorlevel 1 exit /b %errorlevel%
goto built

:build_gnu
echo Using GNU toolchain %GNU_TOOLCHAIN%.
set "CARGO_TARGET_DIR=target\gnu"
set "OUT_ROOT=%CARGO_TARGET_DIR%"
cargo %GNU_TOOLCHAIN% %CARGO_BUILD%
if errorlevel 1 exit /b %errorlevel%
goto built

:built
echo.
echo Built %OUT_ROOT%\%PROFILE%\text-to-text.exe
exit /b 0

:detect_msvc
set "MSVC_OK="
where link.exe >nul 2>nul
if not errorlevel 1 (
	set "MSVC_OK=1"
	exit /b 0
)
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" exit /b 0
set "VSPATH="
for /f "usebackq delims=" %%I in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VSPATH=%%I"
if not defined VSPATH exit /b 0
if not exist "%VSPATH%\VC\Auxiliary\Build\vcvars64.bat" exit /b 0
call "%VSPATH%\VC\Auxiliary\Build\vcvars64.bat" >nul 2>nul
where link.exe >nul 2>nul
if not errorlevel 1 set "MSVC_OK=1"
exit /b 0

:detect_gnu
set "GNU_OK="
set "GNU_TOOLCHAIN="
set "MINGW_BIN="
set "MINGW_OK="
call :mingw_on_path
if defined MINGW_BIN goto gnu_have_mingw

for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\BrechtSanders.WinLibs*") do (
	if exist "%%~D\mingw64\bin\windres.exe" set "MINGW_BIN=%%~D\mingw64\bin"
)
if defined MINGW_BIN goto gnu_have_mingw

for %%D in (
	"C:\msys64\mingw64\bin"
	"C:\msys64\ucrt64\bin"
	"C:\msys64\clang64\bin"
	"C:\tools\msys64\mingw64\bin"
	"%USERPROFILE%\scoop\apps\mingw\current\bin"
	"%USERPROFILE%\scoop\apps\gcc\current\bin"
) do (
	if exist "%%~D\windres.exe" set "MINGW_BIN=%%~D"
)
if defined MINGW_BIN goto gnu_have_mingw

for /d %%D in ("C:\Program Files\WinLibs*" "C:\Program Files (x86)\WinLibs*" "%USERPROFILE%\winlibs*") do (
	if exist "%%~D\mingw64\bin\windres.exe" set "MINGW_BIN=%%~D\mingw64\bin"
	if exist "%%~D\bin\windres.exe" set "MINGW_BIN=%%~D\bin"
)
if not defined MINGW_BIN exit /b 0

:gnu_have_mingw
if /I not "%MINGW_BIN%"=="PATH" set "PATH=%MINGW_BIN%;%PATH%"
where as.exe >nul 2>nul || exit /b 0
where dlltool.exe >nul 2>nul || exit /b 0
where windres.exe >nul 2>nul || exit /b 0
where ar.exe >nul 2>nul || exit /b 0
set "MINGW_OK=1"

rem Prefer the same Rust version that rust-toolchain.toml pins for MSVC.
rustup toolchain list 2>nul | findstr /R /C:"^1.95.0-x86_64-pc-windows-gnu" >nul
if not errorlevel 1 set "GNU_TOOLCHAIN=+1.95.0-x86_64-pc-windows-gnu"
if defined GNU_TOOLCHAIN goto gnu_toolchain_ready

rustup toolchain list 2>nul | findstr /R /C:"^stable-x86_64-pc-windows-gnu" >nul
if not errorlevel 1 set "GNU_TOOLCHAIN=+stable-x86_64-pc-windows-gnu"
if not defined GNU_TOOLCHAIN exit /b 0

:gnu_toolchain_ready
set "GNU_OK=1"
exit /b 0

:mingw_on_path
where as.exe >nul 2>nul || exit /b 0
where dlltool.exe >nul 2>nul || exit /b 0
where windres.exe >nul 2>nul || exit /b 0
where ar.exe >nul 2>nul || exit /b 0
set "MINGW_BIN=PATH"
exit /b 0

:no_msvc
echo error: MSVC was requested but link.exe was not found.
echo Install the "Desktop development with C++" workload in the Visual Studio Installer.
exit /b 1

:no_gnu
echo error: GNU was requested but a usable GNU build environment was not found.
if not defined MINGW_OK (
	echo.
	echo MinGW-w64 was not found, or it is missing as/dlltool/windres/ar.
	echo Install it, for example:
	echo   winget install --id BrechtSanders.WinLibs.POSIX.UCRT -e
	echo Then add its mingw64\bin directory to PATH.
)
if not defined GNU_TOOLCHAIN (
	echo.
	echo Rust's GNU toolchain was not found. Install it with:
	echo   rustup toolchain install 1.95.0-x86_64-pc-windows-gnu
)
exit /b 1

:no_toolchain
echo error: no usable Windows toolchain found.
echo.
echo MSVC:
echo   Install the "Desktop development with C++" workload in the Visual Studio Installer.
echo.
echo GNU:
echo   winget install --id BrechtSanders.WinLibs.POSIX.UCRT -e
echo   Add its mingw64\bin directory to PATH.
echo   rustup toolchain install 1.95.0-x86_64-pc-windows-gnu
exit /b 1

:usage
echo Usage: build.bat [msvc^|gnu] [release^|debug]
echo.
echo   msvc       force the MSVC toolchain
echo   gnu        force the GNU/MinGW toolchain
echo   release    build with --release (default)
echo   debug      build without --release
echo.
echo With no arguments, the script uses MSVC if link.exe is available,
echo otherwise it falls back to a GNU/MinGW toolchain.
exit /b 2
