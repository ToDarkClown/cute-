"""Shared lifecycle for direct S5 checks and Studio previews."""
import ctypes
import os
from contextlib import contextmanager
from pathlib import Path
import shutil
import subprocess
import time

RUNS = Path(__file__).resolve().parents[1] / "tmp/studio-playtest"


@contextmanager
def desktop_lock():
    import msvcrt
    RUNS.mkdir(parents=True, exist_ok=True)
    with (RUNS / "desktop.lock").open("a+b") as lock:
        lock.seek(0)
        try:
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError as error:
            raise RuntimeError("Another Studio desktop run holds the foreground slot.") from error
        yield


def native_engine(path):
    engine = Path(shutil.which(str(path)) or path)
    if engine.name.lower().endswith("_console.exe"):
        native = engine.with_name(engine.name[:-len("_console.exe")] + ".exe")
        if not native.is_file():
            raise FileNotFoundError(f"Direct Godot executable required: {native}")
        return str(native)
    return str(engine)


def check_memory():
    if os.name != "nt":
        return
    # MEMORYSTATUSEX contains two DWORDs followed by seven DWORDLONGs.
    class Memory(ctypes.Structure):
        _fields_ = [("length", ctypes.c_uint32), ("load", ctypes.c_uint32),
                    ("total", ctypes.c_uint64), ("available", ctypes.c_uint64),
                    ("remaining", ctypes.c_uint64 * 5)]
    status = Memory()
    status.length = ctypes.sizeof(status)
    if not ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
        raise ctypes.WinError()
    if status.available < 512 * 1024**2:
        raise RuntimeError("Less than 512 MiB physical memory available")


def run_guarded(command, *, env, logfile, timeout, cwd=None):
    if not 0 < timeout < 1800:
        raise ValueError("Use a short test timeout below 1800 seconds")
    command = [native_engine(command[0]), *command[1:]]
    deadline = time.monotonic() + timeout
    with logfile.open("wb") as log:
        check_memory()
        child = subprocess.Popen(command, env=env, stdout=log, stderr=subprocess.STDOUT, cwd=cwd)
        try:
            while True:
                remaining = deadline - time.monotonic()
                if remaining <= 0:
                    raise subprocess.TimeoutExpired(command, timeout)
                try:
                    return child.wait(timeout=min(remaining, 2))
                except subprocess.TimeoutExpired:
                    check_memory()
        except BaseException as error:
            if child.poll() is None:
                child.kill()
                child.wait(timeout=10)
            error.add_note(f"Godot log: {logfile}")
            raise
