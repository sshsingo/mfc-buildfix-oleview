@echo off
rem Build odltest with VS2008 (v90) against a given source tree, then run it.
rem Usage: build_vs2008.bat <x86|x64> <source root containing iviewers\> <out name> <result file>
rem Used to record the original code's behavior, which VS2022 cannot compile.
rem VS2008 cl fails (D8030) when given several sources at once on this system,
rem so each file is compiled separately and linked with link.exe.
setlocal
if not defined VS90COMNTOOLS set "VS90COMNTOOLS=C:\Program Files (x86)\Microsoft Visual Studio 9.0\Common7\Tools\"
set ARCH=%1
set SRC=%~f2
set NAME=%3
set RESULT=%~f4
set ROOT=%~dp0..
if /i "%ARCH%"=="x64" (set VCARCH=x86_amd64) else (set VCARCH=x86)
call "C:\Program Files (x86)\Microsoft Visual Studio 9.0\VC\vcvarsall.bat" %VCARCH% >nul || exit /b 10

set OUT=%ROOT%\test\out\%NAME%
if exist "%OUT%" rmdir /s /q "%OUT%"
mkdir "%OUT%"
set IV=%SRC%\iviewers
set CLOPT=/nologo /c /W3 /EHsc /MDd /Zi /Od /D_DEBUG /D_AFXDLL /D_CONSOLE /DWIN32 /D_MBCS /I"%IV%" /Fd"%OUT%/vc90.pdb"

for %%F in ("%ROOT%\test\odltest.cpp" "%IV%\dataobj.cpp" "%IV%\dispatch.cpp" "%IV%\guid.cpp" "%IV%\iadvsink.cpp" "%IV%\idataobj.cpp" "%IV%\iviewer.cpp" "%IV%\shadow.cpp" "%IV%\tlblist.cpp" "%IV%\tlbodl.cpp" "%IV%\tlbtree.cpp" "%IV%\tree.cpp" "%IV%\typelib.cpp" "%IV%\util.cpp") do (
  cl %CLOPT% "%%~F" /Fo"%OUT%/%%~nF.obj" >> "%OUT%\build.log" 2>&1
  if errorlevel 1 (
    findstr /c:"error" "%OUT%\build.log"
    exit /b 11
  )
)
link /nologo /DEBUG /SUBSYSTEM:CONSOLE /OUT:"%OUT%\odltest.exe" "%OUT%\*.obj" ole32.lib oleaut32.lib uuid.lib >> "%OUT%\build.log" 2>&1
if errorlevel 1 (
  findstr /c:"error" "%OUT%\build.log"
  exit /b 12
)
"%OUT%\odltest.exe" "%ROOT%\test\typelibs.txt" "%OUT%\odl" > "%RESULT%"
exit /b %errorlevel%
