#ifndef RUNNER_CRASH_GUARD_H_
#define RUNNER_CRASH_GUARD_H_

// Why the program closed last time. In the data folder's `crashes`:
// - `running-<pid>.json` while a window session runs (removed on a normal
//   exit); one left behind by a dead process becomes `unclean-<time>.json`
//   at the next start (closed from outside, power off...);
// - `crash-<time>.txt` (code, module + offset of each frame) and
//   `crash-<time>.dmp` (a small minidump) when the program crashes.
// The Dart side shows them at the next start and puts them in bug reports.

// Call first thing in wWinMain. [gui]: keep the running marker (cts.exe
// passes false: it only records crashes).
void InstallCrashGuard(bool gui);

// Again after the engine started: a library may have set its own filter.
void ReinstallCrashFilter();

#endif  // RUNNER_CRASH_GUARD_H_
