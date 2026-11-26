// iviewers 의 ODL 역컴파일 결과 기록용 콘솔 테스트
// 사용법: odltest <목록 파일> <출력 폴더>
// 목록 파일: 한 줄에 "이름<TAB>타입 라이브러리 경로"
// 출력: 이름.odl (UTF-8), 표준 출력에 이름·결과·바이트 수·해시

#include "stdafx.h"
#include "iviewers.h"
#include "iview.h"
#include "util.h"
#include "iviewer.h"
#include "typelib.h"
#include "tree.h"
#include "tlbodl.h"
#include <stdio.h>

// 보호된 생성자·소멸자를 쓰기 위한 파생 클래스. 창은 만들지 않는다
class COdlDumper : public CTypeLibODLView
{
public:
	COdlDumper() {}
	virtual ~COdlDumper() {}
};

static unsigned int Fnv1a(const unsigned char* p, size_t n)
{
	unsigned int h = 2166136261u;
	for (size_t i = 0; i < n; ++i) { h ^= p[i]; h *= 16777619u; }
	return h;
}

// 스트림의 TCHAR 텍스트를 UTF-8 로 바꿔 MBCS·유니코드 결과를 같은 기준으로 비교한다
static CStringA ToUtf8(const TCHAR* p, int cch)
{
#ifdef _UNICODE
	const WCHAR* w = p;
	int cw = cch;
	CStringW tmp;
#else
	CStringW tmp;
	int cw = ::MultiByteToWideChar(CP_ACP, 0, p, cch, NULL, 0);
	::MultiByteToWideChar(CP_ACP, 0, p, cch, tmp.GetBuffer(cw), cw);
	tmp.ReleaseBuffer(cw);
	const WCHAR* w = tmp;
#endif
	CStringA out;
	int cb = ::WideCharToMultiByte(CP_UTF8, 0, w, cw, NULL, 0, NULL, NULL);
	::WideCharToMultiByte(CP_UTF8, 0, w, cw, out.GetBuffer(cb), cb, NULL, NULL);
	out.ReleaseBuffer(cb);
	return out;
}

static void DumpOne(const CString& name, const CString& path, const CString& outDir)
{
	ITypeLib* ptlb = NULL;
	HRESULT hr = ::LoadTypeLibEx(CT2OLE(path), REGKIND_NONE, &ptlb);
	if (FAILED(hr))
	{
		_tprintf(_T("%s load=FAIL hr=%08lx\n"), (LPCTSTR)name, (unsigned long)hr);
		return;
	}

	IStream* pstm = NULL;
	::CreateStreamOnHGlobal(NULL, TRUE, &pstm);
	COdlDumper dumper;
	BOOL ok = TRUE;
	TRY { hr = dumper.DeCompileTypeLib(pstm, ptlb); }
	CATCH_ALL(e) { ok = FALSE; }
	END_CATCH_ALL
	ptlb->Release();

	STATSTG st = {};
	pstm->Stat(&st, STATFLAG_NONAME);
	HGLOBAL hg = NULL;
	::GetHGlobalFromStream(pstm, &hg);
	const TCHAR* p = (const TCHAR*)::GlobalLock(hg);
	CStringA utf8 = ToUtf8(p, (int)(st.cbSize.QuadPart / sizeof(TCHAR)));
	::GlobalUnlock(hg);
	pstm->Release();

	CFile f;
	if (f.Open(outDir + _T("\\") + name + _T(".odl"), CFile::modeCreate | CFile::modeWrite))
	{
		f.Write((LPCSTR)utf8, utf8.GetLength());
		f.Close();
	}
	_tprintf(_T("%s decompile=%s hr=%08lx bytes=%d hash=%08x\n"), (LPCTSTR)name, ok ? _T("OK") : _T("EXCEPTION"),
		(unsigned long)hr, utf8.GetLength(), Fnv1a((const unsigned char*)(LPCSTR)utf8, utf8.GetLength()));
}

int _tmain(int argc, TCHAR* argv[])
{
	if (!AfxWinInit(::GetModuleHandle(NULL), NULL, ::GetCommandLine(), 0))
		return 1;
	if (argc < 3)
	{
		_tprintf(_T("usage: odltest <list> <out>\n"));
		return 2;
	}
	::CoInitialize(NULL);
	::CreateDirectory(argv[2], NULL);

	CStdioFile list;
	if (!list.Open(argv[1], CFile::modeRead | CFile::typeText))
		return 3;
	CString line;
	while (list.ReadString(line))
	{
		int tab = line.Find(_T('\t'));
		if (tab <= 0) continue;
		CString path = line.Mid(tab + 1);
		TCHAR expanded[MAX_PATH];
		::ExpandEnvironmentStrings(path, expanded, MAX_PATH);
		DumpOne(line.Left(tab), expanded, argv[2]);
	}
	::CoUninitialize();
	return 0;
}
