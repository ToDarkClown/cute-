"""Shared lifecycle for direct S5 checks and Studio previews."""
import ctypes
import os
import re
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


class ImportStalled(TimeoutError):
    """The importer is alive but has stopped advancing."""


class _ImportProgress:
    # Godot 4.7's own task names are stable even with localised progress text.
    _row = re.compile(rb"^\[\s*(\d{1,3})%\s*\]\s+(\w+)\s*\|\s*(.*)$")
    _colour = re.compile(rb"\x1b\[[0-9;]*m")
    _phases = (b"first_scan_filesystem", b"update_scripts_classes",
               b"_update_scan_actions", b"reimport", b"loading_editor_layout")

    def __init__(self, path, now, idle):
        self.path, self.idle, self.last = path, idle, now
        self.offset = 0
        self.high = (-1, -1)
        self.seen = set()
        self.reimport_setup = None
        self.reimport_ready = False
        self.reimport_files = False

    def remaining(self, now):
        # Read only complete new rows, not mtime or byte count. A warning
        # storm, repeated filename or replay of an earlier phase is not work.
        with self.path.open("rb") as stream:
            # Bound work per poll even if the child is continuously noisy.
            end = min(stream.seek(0, os.SEEK_END), self.offset + 1024 * 1024)
            stream.seek(self.offset)
            while self.offset < end:
                line = stream.readline(end - self.offset)
                if not line.endswith(b"\n"):
                    break
                self.offset += len(line)
                match = self._row.match(self._colour.sub(b"", line.strip()))
                if not match:
                    continue
                percent, phase, item = match.groups()
                if phase not in self._phases or int(percent) > 100:
                    continue
                step = (self._phases.index(phase), int(percent))
                is_file = phase in (b"_update_scan_actions", b"reimport") and re.fullmatch(
                    rb"[^:|]+\.[a-zA-Z0-9]+", item)
                # Godot 4.7 uses "reimport" twice: a repeated, localised
                # preparation message reaches 99%, then real files start at
                # 0%. Only the first file can open that second counter.
                begin_files = (phase == b"reimport" and is_file and step[1] == 0
                               and self.high == (step[0], 99) and self.reimport_ready
                               and not self.reimport_files)
                if step < self.high and not begin_files:
                    continue
                if phase == b"reimport" and not self.reimport_files:
                    if is_file:
                        self.reimport_files = True
                    elif 0 < step[1] < 99 and item:
                        self.reimport_setup = item
                    elif step[1] == 99 and item == self.reimport_setup:
                        self.reimport_ready = True
                new_file = False
                if is_file:
                    key = (phase, item)
                    new_file = key not in self.seen
                    self.seen.add(key)
                if step > self.high or new_file:
                    self.high, self.last = step, now
        remaining = self.idle - (now - self.last)
        if remaining <= 0:
            phase, percent = self.high
            where = self._phases[phase].decode() + f" {percent}%" if phase >= 0 else "no scan progress"
            raise ImportStalled(f"no new import progress for {self.idle}s ({where})")
        return remaining


def run_guarded(command, *, env, logfile, timeout, cwd=None, import_idle=None):
    if not 0 < timeout < 1800:
        raise ValueError("Use a short test timeout below 1800 seconds")
    command = [native_engine(command[0]), *command[1:]]
    start = time.monotonic()
    deadline = start + timeout
    progress = None
    if import_idle is not None:
        if "--import" not in command or not 0 < import_idle <= timeout:
            raise ValueError("Import idle guard requires --import and a bounded timeout")
        progress = _ImportProgress(logfile, start, import_idle)
    with logfile.open("wb") as log:
        check_memory()
        child = subprocess.Popen(command, env=env, stdout=log, stderr=subprocess.STDOUT, cwd=cwd)
        try:
            while True:
                now = time.monotonic()
                remaining = deadline - now
                if remaining <= 0:
                    raise subprocess.TimeoutExpired(command, timeout)
                if progress is not None:
                    remaining = min(remaining, progress.remaining(now))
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
