"""Current-user task host. Runs the installed supervisor and records exit status."""
import ctypes
import datetime
import json
import os
from pathlib import Path
import subprocess
import sys

def main():
    root = Path(__file__).resolve().parent.parent
    logs = root / "logs"
    logs.mkdir(exist_ok=True)
    log = logs / "task-host.jsonl"
    if log.exists() and log.stat().st_size > 2 * 1024 * 1024:
        log.replace(logs / "task-host.previous.jsonl")
    def record(**row):
        with log.open("a", encoding="utf-8") as f:
            f.write(json.dumps(dict(at=datetime.datetime.now().astimezone().isoformat(), pid=os.getpid(), **row)) + "\n")
    session = ctypes.c_ulong()
    ctypes.windll.kernel32.ProcessIdToSessionId(os.getpid(), ctypes.byref(session))
    record(event="start", console_cp=ctypes.windll.kernel32.GetConsoleCP(), session=session.value)
    if (root / "disabled.flag").exists():
        record(event="disabled")
        return 0
    ps = Path(os.environ["SystemRoot"]) / "System32" / "WindowsPowerShell" / "v1.0" / "powershell.exe"
    script = root / "supervisor.ps1"
    if not script.is_file() or not ps.is_file():
        record(event="missing_runtime")
        return 2
    try:
        with (logs / "task-host-output.log").open("wb") as out:
            child = subprocess.Popen([str(ps), "-NoProfile", "-NonInteractive", "-File", str(script)],
                                     cwd=root, stdin=subprocess.DEVNULL, stdout=out, stderr=out,
                                     creationflags=subprocess.CREATE_NO_WINDOW)
            record(event="child_started", child_pid=child.pid)
            code = child.wait()
        record(event="child_exit", code=code, hex=hex(code & 0xffffffff))
        return 0 if code == 0 else 1
    except Exception as exc:
        record(event="host_error", error=type(exc).__name__)
        return 2

if __name__ == "__main__":
    sys.exit(main())
