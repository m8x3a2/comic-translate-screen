#include "crash_guard.h"

#include <windows.h>
#include <dbghelp.h>
#include <shlobj.h>

#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cwchar>
#include <string>

#ifndef FLUTTER_VERSION
#define FLUTTER_VERSION "?"
#endif

namespace {

// Everything the handler needs is ready before a crash: no allocations there.
wchar_t g_dir[MAX_PATH] = L"";
wchar_t g_running[MAX_PATH] = L"";
LONG g_handling = 0;
bool g_gui = false;

std::wstring DataDir() {
  wchar_t env[MAX_PATH];
  const DWORD n = GetEnvironmentVariableW(L"CTS_DATA_DIR", env, MAX_PATH);
  if (n > 0 && n < MAX_PATH) return env;
  PWSTR local = nullptr;
  std::wstring dir;
  if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr, &local))) {
    dir = std::wstring(local) + L"\\ComicTranslateScreen";
#ifdef CTS_TEST_BUILD
    dir += L"Test";
#endif
  }
  CoTaskMemFree(local);
  return dir;
}

void Stamp(wchar_t* out, size_t size) {
  SYSTEMTIME t;
  GetLocalTime(&t);
  swprintf_s(out, size, L"%04u%02u%02u-%02u%02u%02u", t.wYear, t.wMonth, t.wDay, t.wHour, t.wMinute,
             t.wSecond);
}

void WriteAll(HANDLE file, const char* text) {
  DWORD written = 0;
  WriteFile(file, text, static_cast<DWORD>(strlen(text)), &written, nullptr);
}

// "name.dll+0x1234" for an address (module file name only).
void DescribeAddress(DWORD64 address, char* out, size_t size) {
  HMODULE module = nullptr;
  if (GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                         reinterpret_cast<LPCWSTR>(address), &module) &&
      module != nullptr) {
    wchar_t path[MAX_PATH];
    const DWORD n = GetModuleFileNameW(module, path, MAX_PATH);
    const wchar_t* name = path;
    for (DWORD i = 0; i < n; i++) {
      if (path[i] == L'\\' || path[i] == L'/') name = path + i + 1;
    }
    char narrow[MAX_PATH];
    WideCharToMultiByte(CP_UTF8, 0, name, -1, narrow, MAX_PATH, nullptr, nullptr);
    sprintf_s(out, size, "%s+0x%llx", narrow,
              static_cast<unsigned long long>(address - reinterpret_cast<DWORD64>(module)));
  } else {
    sprintf_s(out, size, "?+0x%llx", static_cast<unsigned long long>(address));
  }
}

// The frames of a thread from its context (x64 unwind tables, no symbols).
void WriteFrames(HANDLE file, CONTEXT context) {
  char line[512];
  char where[400];
  for (int i = 0; i < 48; i++) {
    if (context.Rip == 0) {
      // A call through a null pointer: the caller's address is on the stack.
      if (i != 0 || context.Rsp == 0) break;
      WriteAll(file, "  ?+0x0\n");
      context.Rip = *reinterpret_cast<DWORD64*>(context.Rsp);
      context.Rsp += 8;
      continue;
    }
    DescribeAddress(context.Rip, where, sizeof(where));
    sprintf_s(line, sizeof(line), "  %s\n", where);
    WriteAll(file, line);
    DWORD64 image_base = 0;
    PRUNTIME_FUNCTION function = RtlLookupFunctionEntry(context.Rip, &image_base, nullptr);
    if (function == nullptr) {
      // A leaf function: the return address is on top of the stack.
      if (context.Rsp == 0) break;
      context.Rip = *reinterpret_cast<DWORD64*>(context.Rsp);
      context.Rsp += 8;
    } else {
      PVOID handler_data = nullptr;
      DWORD64 establisher = 0;
      RtlVirtualUnwind(UNW_FLAG_NHANDLER, image_base, context.Rip, function, &context, &handler_data,
                       &establisher, nullptr);
    }
  }
}

const char* CodeName(DWORD code) {
  switch (code) {
    case EXCEPTION_ACCESS_VIOLATION: return "access_violation";
    case EXCEPTION_STACK_OVERFLOW: return "stack_overflow";
    case EXCEPTION_ILLEGAL_INSTRUCTION: return "illegal_instruction";
    case EXCEPTION_INT_DIVIDE_BY_ZERO: return "divide_by_zero";
    case 0xC0000409: return "fail_fast";
    case 0xC0000374: return "heap_corruption";
    case 0xE06D7363: return "cpp_exception";
    default: return "other";
  }
}

// Writes crash-<time>.txt (and .dmp when [pointers] is given).
void Record(const char* kind, DWORD code, const CONTEXT* context, EXCEPTION_POINTERS* pointers,
            const char* extra) {
  if (g_dir[0] == 0) return;
  wchar_t stamp[32];
  Stamp(stamp, 32);
  wchar_t path[MAX_PATH];
  swprintf_s(path, MAX_PATH, L"%s\\crash-%s.txt", g_dir, stamp);
  HANDLE file = CreateFileW(path, GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file != INVALID_HANDLE_VALUE) {
    char line[600];
    char where[400] = "";
    if (context != nullptr) DescribeAddress(context->Rip, where, sizeof(where));
    sprintf_s(line, sizeof(line),
              "kind=%s\ncode=0x%08lX\nname=%s\nwhere=%s\nversion=%s\nprocess=%s\npid=%lu\nthread=%lu\n", kind,
              code, CodeName(code), where, FLUTTER_VERSION, g_gui ? "gui" : "cli", GetCurrentProcessId(),
              GetCurrentThreadId());
    WriteAll(file, line);
    if (extra != nullptr && extra[0] != 0) WriteAll(file, extra);
    if (context != nullptr) {
      WriteAll(file, "frames:\n");
      WriteFrames(file, *context);
    }
    CloseHandle(file);
  }
  if (pointers != nullptr) {
    swprintf_s(path, MAX_PATH, L"%s\\crash-%s.dmp", g_dir, stamp);
    HANDLE dump = CreateFileW(path, GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (dump != INVALID_HANDLE_VALUE) {
      MINIDUMP_EXCEPTION_INFORMATION info{GetCurrentThreadId(), pointers, FALSE};
      MiniDumpWriteDump(GetCurrentProcess(), GetCurrentProcessId(), dump,
                        static_cast<MINIDUMP_TYPE>(MiniDumpNormal | MiniDumpWithThreadInfo |
                                                   MiniDumpWithUnloadedModules),
                        &info, nullptr, nullptr);
      CloseHandle(dump);
    }
  }
  // The crash is told by its own file; the marker would say "unclean" again.
  if (g_running[0] != 0) DeleteFileW(g_running);
}

LONG WINAPI OnUnhandled(EXCEPTION_POINTERS* pointers) {
  if (InterlockedExchange(&g_handling, 1) != 0) return EXCEPTION_CONTINUE_SEARCH;
  const EXCEPTION_RECORD* record = pointers->ExceptionRecord;
  char extra[200] = "";
  if (record->ExceptionCode == EXCEPTION_ACCESS_VIOLATION && record->NumberParameters >= 2) {
    const ULONG_PTR op = record->ExceptionInformation[0];
    sprintf_s(extra, sizeof(extra), "access=%s 0x%llx\n", op == 0 ? "read" : op == 1 ? "write" : "execute",
              static_cast<unsigned long long>(record->ExceptionInformation[1]));
  }
  Record("exception", record->ExceptionCode, pointers->ContextRecord, pointers, extra);
  // Windows still records the crash and ends the process as before.
  return EXCEPTION_CONTINUE_SEARCH;
}

void OnAbort(int) {
  if (InterlockedExchange(&g_handling, 1) != 0) return;
  CONTEXT context{};
  RtlCaptureContext(&context);
  Record("abort", 0, &context, nullptr, "");
}

void OnPureCall() {
  OnAbort(0);
  std::abort();
}

// Whether the process [pid] still runs and started at [start] (FILETIME).
bool StillRunning(DWORD pid, unsigned long long start) {
  HANDLE process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
  if (process == nullptr) return false;
  FILETIME created, exited, kernel, user;
  bool same = false;
  DWORD code = 0;
  if (GetProcessTimes(process, &created, &exited, &kernel, &user) && GetExitCodeProcess(process, &code) &&
      code == STILL_ACTIVE) {
    const unsigned long long t = (static_cast<unsigned long long>(created.dwHighDateTime) << 32) | created.dwLowDateTime;
    same = t == start;
  }
  CloseHandle(process);
  return same;
}

unsigned long long OwnStart() {
  FILETIME created, exited, kernel, user;
  GetProcessTimes(GetCurrentProcess(), &created, &exited, &kernel, &user);
  return (static_cast<unsigned long long>(created.dwHighDateTime) << 32) | created.dwLowDateTime;
}

// running-<pid>.json of sessions that ended without a normal exit or a
// recorded crash → unclean-<time>.json.
void CollectUnclean() {
  WIN32_FIND_DATAW found;
  wchar_t pattern[MAX_PATH];
  swprintf_s(pattern, MAX_PATH, L"%s\\running-*.json", g_dir);
  HANDLE search = FindFirstFileW(pattern, &found);
  if (search == INVALID_HANDLE_VALUE) return;
  do {
    wchar_t path[MAX_PATH];
    swprintf_s(path, MAX_PATH, L"%s\\%s", g_dir, found.cFileName);
    unsigned long pid = 0;
    unsigned long long start = 0;
    FILE* f = nullptr;
    if (_wfopen_s(&f, path, L"rb") == 0 && f != nullptr) {
      char text[512] = "";
      const size_t n = fread(text, 1, sizeof(text) - 1, f);
      text[n] = 0;
      fclose(f);
      const char* p = strstr(text, "\"pid\":");
      if (p != nullptr) pid = strtoul(p + 6, nullptr, 10);
      p = strstr(text, "\"start\":");
      if (p != nullptr) start = _strtoui64(p + 8, nullptr, 10);
    }
    if (pid != 0 && StillRunning(pid, start)) continue;
    wchar_t target[MAX_PATH];
    swprintf_s(target, MAX_PATH, L"%s\\unclean-%llu-%lu.json", g_dir, start, pid);
    MoveFileExW(path, target, MOVEFILE_REPLACE_EXISTING);
  } while (FindNextFileW(search, &found));
  FindClose(search);
}

void WriteRunning() {
  swprintf_s(g_running, MAX_PATH, L"%s\\running-%lu.json", g_dir, GetCurrentProcessId());
  FILE* f = nullptr;
  if (_wfopen_s(&f, g_running, L"wb") != 0 || f == nullptr) {
    g_running[0] = 0;
    return;
  }
  SYSTEMTIME t;
  GetSystemTime(&t);
  fprintf(f, "{\"pid\":%lu,\"start\":%llu,\"started\":\"%04u-%02u-%02uT%02u:%02u:%02uZ\",\"version\":\"%s\"}\n",
          GetCurrentProcessId(), OwnStart(), t.wYear, t.wMonth, t.wDay, t.wHour, t.wMinute, t.wSecond,
          FLUTTER_VERSION);
  fclose(f);
}

void RemoveRunning() {
  if (g_running[0] != 0) DeleteFileW(g_running);
  g_running[0] = 0;
}

}  // namespace

void InstallCrashGuard(bool gui) {
  g_gui = gui;
  const std::wstring dir = DataDir();
  if (!dir.empty()) {
#ifdef CTS_TEST_BUILD
    // Keep the native crash reports and the Dart app on the same test profile.
    _wputenv_s(L"CTS_DATA_DIR", dir.c_str());
#endif
    const std::wstring crashes = dir + L"\\crashes";
    SHCreateDirectoryExW(nullptr, crashes.c_str(), nullptr);
    wcsncpy_s(g_dir, crashes.c_str(), _TRUNCATE);
  }
  if (gui && g_dir[0] != 0) {
    CollectUnclean();
    WriteRunning();
    // A normal end of wWinMain and Dart's exit() both pass here.
    std::atexit(RemoveRunning);
  }
  SetUnhandledExceptionFilter(OnUnhandled);
  signal(SIGABRT, OnAbort);
  _set_purecall_handler(OnPureCall);
}

void ReinstallCrashFilter() { SetUnhandledExceptionFilter(OnUnhandled); }
