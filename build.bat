@echo off
REM 32-bit build for Windows 7+. Run from "x86 Native Tools Command Prompt for VS 2019".
REM 1) Edit these two paths:
set VCPKG_ROOT=C:\vcpkg
set QT_DIR=C:\Qt\5.15.2\msvc2019
cmake -S . -B build -A Win32 -DCMAKE_TOOLCHAIN_FILE=%VCPKG_ROOT%\scripts\buildsystems\vcpkg.cmake -DVCPKG_TARGET_TRIPLET=x86-windows -DCMAKE_PREFIX_PATH=%QT_DIR% || exit /b 1
cmake --build build --config Release || exit /b 1
%QT_DIR%\bin\windeployqt.exe --qmldir qml --release build\Release\Torrix.exe
echo.
echo Done. Run build\Release\Torrix.exe
