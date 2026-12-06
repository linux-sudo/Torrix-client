# Torrix

A fast, modern BitTorrent client for Windows 7+ (32-bit). Qt 5.15 (QML) UI on top of libtorrent 2.

## Build

Prereqs: VS 2019 Build Tools (C++), CMake 3.21+, Git, vcpkg (bootstrapped at C:\vcpkg),
Qt 5.15.2 "MSVC 2019 32-bit" kit (C:\Qt\5.15.2\msvc2019).

1. Open "x86 Native Tools Command Prompt for VS 2019"
2. cd into this folder
3. build.bat   (first run compiles libtorrent/boost/openssl: 20-40 min)
4. build\Release\Torrix.exe

On Windows 7 install: Service Pack 1, KB2999226 and the VC++ 2015-2019 x86 redistributable.
If the window is blank, run: set QT_QUICK_BACKEND=software
