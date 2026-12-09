extends RefCounted

const DEFAULT := [KEY_Q, 2]
const LEGACY_DEFAULT := [KEY_ESCAPE, 0]
const WINDOWS_KEYS := {
	KEY_ESCAPE: 0x1B, KEY_SPACE: 0x20, KEY_TAB: 0x09, KEY_BACKSPACE: 0x08,
	KEY_ENTER: 0x0D, KEY_INSERT: 0x2D, KEY_DELETE: 0x2E, KEY_HOME: 0x24,
	KEY_END: 0x23, KEY_PAGEUP: 0x21, KEY_PAGEDOWN: 0x22, KEY_LEFT: 0x25,
	KEY_UP: 0x26, KEY_RIGHT: 0x27, KEY_DOWN: 0x28,
}
# Only the selected key and its modifiers are queried. The pipe carries
# configuration and single-byte trigger notifications for this process.
const HELPER := """
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;

public static class GardenGuardHotkey {
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr window, int command);
    [DllImport("user32.dll")] static extern int GetWindowLongW(IntPtr window, int index);
    [DllImport("user32.dll")] static extern int SetWindowLongW(IntPtr window, int index, int value);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr window);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window, out int processId);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern IntPtr GetShellWindow();
    [DllImport("user32.dll")] static extern IntPtr GetDesktopWindow();
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr window, uint flags);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(Point point, uint flags);
    [DllImport("user32.dll")] static extern bool GetMonitorInfoW(IntPtr monitor, ref MonitorInfo info);
    [DllImport("user32.dll")] static extern bool IsZoomed(IntPtr window);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll")] static extern bool GetGUIThreadInfo(uint threadId, ref GuiThreadInfo info);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr window, int attribute, out Rect bounds, int size);
    [StructLayout(LayoutKind.Sequential)] struct Point { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct Rect { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] struct MonitorInfo { public int Size; public Rect Monitor, Work; public uint Flags; }
    [StructLayout(LayoutKind.Sequential)] struct GuiThreadInfo {
        public int Size, Flags;
        public IntPtr Active, Focus, Capture, MenuOwner, MoveSize, Caret;
        public Rect CaretRect;
    }
    static bool Down(int key) { return GetAsyncKeyState(key) < 0; }

    static bool ForegroundFullscreen(int ownPid, Point overlay) {
        var foreground = GetForegroundWindow();
        if (foreground == IntPtr.Zero || foreground == GetShellWindow() || foreground == GetDesktopWindow() ||
            IsIconic(foreground) || IsZoomed(foreground)) return false;
        int owner;
        GetWindowThreadProcessId(foreground, out owner);
        if (owner == 0 || owner == ownPid) return false;
        const int caption = 0x00C00000, thickFrame = 0x00040000;
        int style = GetWindowLongW(foreground, -16);
        if ((style & caption) == caption || (style & thickFrame) != 0) return false;
        var monitor = MonitorFromWindow(foreground, 0);
        if (monitor == IntPtr.Zero || monitor != MonitorFromPoint(overlay, 0)) return false;
        var info = new MonitorInfo { Size = Marshal.SizeOf(typeof(MonitorInfo)) };
        Rect bounds;
        if (!GetMonitorInfoW(monitor, ref info) ||
            DwmGetWindowAttribute(foreground, 9, out bounds, Marshal.SizeOf(typeof(Rect))) != 0) return false;
        return Math.Abs(bounds.Left - info.Monitor.Left) <= 2 && Math.Abs(bounds.Top - info.Monitor.Top) <= 2 &&
            Math.Abs(bounds.Right - info.Monitor.Right) <= 2 && Math.Abs(bounds.Bottom - info.Monitor.Bottom) <= 2;
    }

    // Godot's no-focus subwindows need WS_EX_APPWINDOW to appear on the taskbar.
    static void AddTaskbarButton(IntPtr window) {
        const int extendedStyle = -20, appWindow = 0x40000, noActivate = 0x08000000;
        const uint keepPlacement = 0x1 | 0x2 | 0x4 | 0x10; // size, position, Z order, activation
        int style = GetWindowLongW(window, extendedStyle);
        if ((style & noActivate) == 0 || (style & appWindow) != 0 || !IsWindowVisible(window)) return;
        // Refresh the shell's classification by hiding and showing the same HWND.
        bool minimized = IsIconic(window);
        SetWindowPos(window, IntPtr.Zero, 0, 0, 0, 0, keepPlacement | 0x80);
        SetWindowLongW(window, extendedStyle, style | appWindow);
        ShowWindowAsync(window, minimized ? 7 : 8); // SW_SHOWMINNOACTIVE / SW_SHOWNA
    }

    public static void Run(int parentId, long windowHandle, int key, int modifiers) {
        var parent = Process.GetProcessById(parentId);
        var window = new IntPtr(windowHandle);
        var commands = new ConcurrentQueue<string>();
        Task.Factory.StartNew(() => {
            string line;
            while ((line = Console.ReadLine()) != null) commands.Enqueue(line);
        }, TaskCreationOptions.LongRunning);
        var output = Console.OpenStandardOutput();
        Action<byte> send = signal => { output.WriteByte(signal); output.Flush(); };
        bool held = Down(key);
        bool monitorFullscreen = false;
        Point overlay = new Point();
        long nextSample = 0;
        int windowOwner;
        uint mainThread = GetWindowThreadProcessId(window, out windowOwner);
        bool moveSizing = false;
        var clock = Stopwatch.StartNew();
        try { SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch (EntryPointNotFoundException) {}
        send(82);
        while (!parent.HasExited) {
            string command;
            while (commands.TryDequeue(out command)) {
                if (command == "hide") ShowWindowAsync(window, 0);
                else if (command == "show") ShowWindowAsync(window, 5);
                else {
                    var parts = command.Split(' ');
                    if (parts[0] == "fullscreen") {
                        monitorFullscreen = parts.Length == 3;
                        if (monitorFullscreen) overlay = new Point { X = int.Parse(parts[1]), Y = int.Parse(parts[2]) };
                        continue;
                    }
                    if (parts[0] == "taskbar" || parts[0] == "minimize" || parts[0] == "raise") {
                        var target = new IntPtr(long.Parse(parts[1]));
                        int owner;
                        GetWindowThreadProcessId(target, out owner);
                        if (owner == parentId && IsWindowVisible(target)) {
                            if (parts[0] == "raise")
                                SetWindowPos(target, IntPtr.Zero, 0, 0, 0, 0, 0x1 | 0x2 | 0x10);
                            else {
                                AddTaskbarButton(target);
                                if (parts[0] == "minimize") ShowWindowAsync(target, 7); // SW_SHOWMINNOACTIVE
                            }
                        }
                        continue;
                    }
                    key = int.Parse(parts[0]);
                    modifiers = int.Parse(parts[1]);
                    held = key != 0 && Down(key);
                }
            }
            bool pressed = key != 0 && Down(key);
            if (pressed && !held) {
                int active = (Down(0x11) ? 1 : 0) | (Down(0x12) ? 2 : 0) |
                    (Down(0x10) ? 4 : 0) | (Down(0x5B) || Down(0x5C) ? 8 : 0);
                if (active == modifiers) send(80);
            }
            held = pressed;
            if (monitorFullscreen && clock.ElapsedMilliseconds >= nextSample) {
                nextSample = clock.ElapsedMilliseconds + 450;
                send(ForegroundFullscreen(parentId, overlay) ? (byte)70 : (byte)78);
            }
            if (mainThread != 0) {
                var gui = new GuiThreadInfo { Size = Marshal.SizeOf(typeof(GuiThreadInfo)) };
                bool nowMoveSizing = GetGUIThreadInfo(mainThread, ref gui) && (gui.Flags & 2) != 0;
                if (nowMoveSizing != moveSizing) {
                    moveSizing = nowMoveSizing;
                    send(moveSizing ? (byte)77 : (byte)109);
                }
            }
            Thread.Sleep(8);
        }
    }
}
'@
[GardenGuardHotkey]::Run(%d, %d, %d, %d)
"""

var runner: Dictionary = {}
var ready := false
var fullscreen_sample := -1
var in_move_size := false

static func virtual_key(key: int) -> int:
	if (key >= KEY_A and key <= KEY_Z) or (key >= KEY_0 and key <= KEY_9):
		return key
	if key >= KEY_F1 and key <= KEY_F24:
		return 0x70 + key - KEY_F1
	return WINDOWS_KEYS.get(key, 0)

static func valid(binding: Variant) -> bool:
	if not binding is Array or binding.size() != 2:
		return false
	for value in binding:
		if not (value is int or value is float) or not is_finite(value) or value < 0 or value > KEY_F24 or value != int(value):
			return false
	return binding[1] <= 15 and virtual_key(int(binding[0])) != 0

static func from_event(event: InputEventKey) -> Array:
	var modifiers := int(event.ctrl_pressed) | (int(event.alt_pressed) << 1) | (int(event.shift_pressed) << 2) | (int(event.meta_pressed) << 3)
	return [event.keycode, modifiers]

static func label(binding: Array) -> String:
	var names := PackedStringArray()
	for item in [[1, "Ctrl"], [2, "Alt"], [4, "Shift"], [8, "Win"]]:
		if int(binding[1]) & item[0]:
			names.append(item[1])
	names.append(OS.get_keycode_string(int(binding[0])))
	return "+".join(names)

func start(binding: Array, window: Window) -> void:
	if OS.get_name() != "Windows" or DisplayServer.get_name() == "headless":
		return
	var executable := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	var window_handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, window.get_window_id())
	var script := HELPER % [OS.get_process_id(), window_handle, virtual_key(int(binding[0])), int(binding[1])]
	var utf16 := script.to_utf16_buffer()
	runner=OS.execute_with_pipe(executable, ["-NoProfile", "-NonInteractive", "-EncodedCommand", Marshalls.raw_to_base64(utf16)], false)

func poll() -> int:
	if runner.is_empty():
		return 0
	var presses := 0
	var pipe: FileAccess = runner.stdio
	for signal_byte in pipe.get_buffer(64):
		if signal_byte == 82:
			ready=true
		elif signal_byte == 80:
			presses+=1
		elif signal_byte in [70, 78]:
			fullscreen_sample = int(signal_byte == 70)
		elif signal_byte in [77, 109]:
			in_move_size = signal_byte == 77
	if not OS.is_process_running(runner.pid):
		runner={}
		ready=false
		fullscreen_sample = -1
		in_move_size = false
	return presses

func command(value: String) -> void:
	if not runner.is_empty():
		var pipe: FileAccess = runner.stdio
		pipe.store_line(value)

func window_command(action: String, window: Window) -> void:
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, window.get_window_id())
	if handle != 0:
		command("%s %d" % [action, handle])

func configure(binding: Array) -> void:
	command("%d %d" % [virtual_key(int(binding[0])), int(binding[1])])

func stop() -> void:
	if not runner.is_empty():
		OS.kill(runner.pid)
		runner={}
	ready=false
	in_move_size=false
