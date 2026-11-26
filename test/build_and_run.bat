@echo off
rem Build odltest for one charset (MBCS/UNICODE) and one arch (x86/x64), then run it.
rem Usage: build_and_run.bat <MBCS|UNICODE> <x86|x64> <result file> [extra cl options]
rem odltest.cpp is UTF-8, so /utf-8 is required on Korean (CP949) systems.
setlocal
set CHARSET=%1
set ARCH=%2
set RESULT=%~f3
set EXTRA=%~4
set ROOT=%~dp0..
call "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvarsall.bat" %ARCH% >nul || exit /b 10

set OUT=%ROOT%\test\out\%CHARSET%_%ARCH%
if exist "%OUT%" rmdir /s /q "%OUT%"
mkdir "%OUT%"

if /i "%CHARSET%"=="UNICODE" (set DEFS=/DUNICODE /D_UNICODE) else (set DEFS=/D_MBCS)
set IV=%ROOT%\src\iviewers
set SRCS="%IV%\dataobj.cpp" "%IV%\dispatch.cpp" "%IV%\guid.cpp" "%IV%\iadvsink.cpp" "%IV%\idataobj.cpp" "%IV%\iviewer.cpp" "%IV%\shadow.cpp" "%IV%\tlblist.cpp" "%IV%\tlbodl.cpp" "%IV%\tlbtree.cpp" "%IV%\tree.cpp" "%IV%\typelib.cpp" "%IV%\util.cpp"

cl /nologo /utf-8 /W3 /EHsc /MDd /Zi /Od /D_DEBUG /D_AFXDLL /D_CONSOLE /DWIN32 %DEFS% %EXTRA% /I"%IV%" ^
   "%ROOT%\test\odltest.cpp" %SRCS% ^
   /Fo"%OUT%\\" /Fd"%OUT%\\" /Fe"%OUT%\odltest.exe" /link /SUBSYSTEM:CONSOLE ole32.lib oleaut32.lib uuid.lib > "%OUT%\build.log" 2>&1
if errorlevel 1 (
  type "%OUT%\build.log" | findstr /c:"error" 
  exit /b 11
)
"%OUT%\odltest.exe" "%ROOT%\test\typelibs.txt" "%OUT%\odl" > "%RESULT%"
exit /b %errorlevel%
