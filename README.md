# MFC Build Restoration Case Study: oleview

A VS2008 MFC project that no longer builds on VS2022 → restored, converted to Unicode, and checked against the original built with VS2008.

The VS2022 compile errors turned out to hide a real 64-bit bug in the original (garbled help strings on x64).

- Report (Korean, with English summary): [docs/BUILDFIX_REPORT.md](docs/BUILDFIX_REPORT.md)
- Source: `src/` (oleview.exe + iviewers.dll)
- Tests: `test/` (type library decompile harness, VS2022 and VS2008 build scripts, results)
- History: one git commit per step

Original code: [microsoft/VCSamples](https://github.com/microsoft/VCSamples) `VC2008Samples/MFC/ole/oleview`, MIT License (see `LICENSE-Microsoft-VCSamples.txt`).
