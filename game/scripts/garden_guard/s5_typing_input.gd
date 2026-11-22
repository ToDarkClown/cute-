extends RefCounted

# WinForms supplies a private message window in the existing Windows PowerShell
# runtime. Only animation lanes cross the pipe, never text or key codes.
const HELPER := """
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @'
using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public sealed class TypingInput : NativeWindow {
    [StructLayout(LayoutKind.Sequential)]
    struct Device {
        public ushort Page, Usage;
        public uint Flags;
        public IntPtr Target;
    }
    [DllImport("user32.dll", SetLastError=true)]
    static extern bool RegisterRawInputDevices(Device[] devices, uint count, uint size);
    [DllImport("user32.dll")]
    static extern uint GetRawInputData(IntPtr handle, uint command, byte[] data, ref uint size, uint headerSize);

    readonly int headerSize = 8 + 2 * IntPtr.Size;
    readonly byte[] data = new byte[64];
    readonly Stream output = Console.OpenStandardOutput();
    // Active physical keys are kept only to model release and simultaneous presses.
    readonly byte[] held = new byte[512];
    readonly int[] counts = new int[3];

    public static void Run(int parentId) {
        using (var parent = Process.GetProcessById(parentId))
        using (var timer = new Timer()) {
            var window = new TypingInput();
            window.CreateHandle(new CreateParams());
            var device = new Device { Page = 1, Usage = 6, Flags = 0x100, Target = window.Handle };
            if (!RegisterRawInputDevices(new[] {device}, 1, (uint)Marshal.SizeOf(typeof(Device)))) {
                window.DestroyHandle();
                return;
            }
            window.Send(82);
            timer.Interval = 250;
            timer.Tick += delegate { if (parent.HasExited) Application.ExitThread(); };
            timer.Start();
            try { Application.Run(); } finally { window.DestroyHandle(); }
        }
    }

    void Send(byte value) {
        output.WriteByte(value);
        output.Flush();
    }

    static byte Lane(int scan, int flags) {
        if (scan == 0x39 && (flags & 6) == 0) return 9; // Space
        if (scan == 0x1C) return 3; // Enter, including the numeric keypad
        if ((flags & 6) == 0 &&
            (scan >= 0x02 && scan <= 0x06 || scan >= 0x10 && scan <= 0x14 ||
             scan >= 0x1E && scan <= 0x22 || scan >= 0x2C && scan <= 0x30 ||
             scan == 0x29 || scan == 0x0F || scan == 0x3A || scan == 0x2A)) return 1;
        return 2;
    }

    protected override void WndProc(ref Message message) {
        if (message.Msg == 0xFF) {
            uint size = (uint)data.Length;
            uint read = GetRawInputData(message.LParam, 0x10000003, data, ref size, (uint)headerSize);
            if (read != UInt32.MaxValue && read >= headerSize + 16 && BitConverter.ToInt32(data, 0) == 1) {
                int scan = BitConverter.ToUInt16(data, headerSize);
                int flags = BitConverter.ToUInt16(data, headerSize + 2);
                int key = BitConverter.ToUInt16(data, headerSize + 6);
                if (scan > 0 && scan < 128 && key != 255) {
                    int index = scan | ((flags & 6) << 6);
                    if ((flags & 1) == 0) {
                        byte lane = Lane(scan, flags);
                        int hand = lane == 9 ? 2 : lane == 1 ? 0 : 1;
                        bool repeat = held[index] != 0;
                        if (!repeat) { held[index] = lane; counts[hand]++; }
                        Send(repeat ? (byte)(lane == 9 ? 11 : lane + 5) : lane);
                    } else if (held[index] != 0) {
                        int hand = held[index] == 9 ? 2 : held[index] == 1 ? 0 : 1;
                        held[index] = 0;
                        if (--counts[hand] == 0) Send((byte)(hand == 2 ? 10 : 4 + hand));
                    }
                }
            }
        }
        base.WndProc(ref message);
    }
}
'@
[TypingInput]::Run(%d)
"""

var runner: Dictionary = {}
var ready := false

func start() -> void:
	if OS.get_name() != "Windows" or DisplayServer.get_name() == "headless":
		return
	var executable := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	var encoded := Marshalls.raw_to_base64((HELPER % OS.get_process_id()).to_utf16_buffer())
	runner = OS.execute_with_pipe(executable, ["-NoProfile", "-NonInteractive", "-EncodedCommand", encoded], false)

func poll() -> PackedByteArray:
	if runner.is_empty():
		return PackedByteArray()
	var pipe: FileAccess = runner.stdio
	var signals := pipe.get_buffer(256)
	if 82 in signals:
		ready = true
	if not OS.is_process_running(runner.pid):
		runner = {}
		ready = false
	return signals

func stop() -> void:
	if not runner.is_empty():
		OS.kill(runner.pid)
	runner = {}
	ready = false

