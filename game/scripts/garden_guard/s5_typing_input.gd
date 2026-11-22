extends RefCounted

# WinForms supplies a private message window in the existing Windows PowerShell
# runtime. Only physical key identities and release flags cross the local pipe.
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
    readonly byte[] packet = new byte[2];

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
            window.Send(0);
            timer.Interval = 250;
            timer.Tick += delegate { if (parent.HasExited) Application.ExitThread(); };
            timer.Start();
            try { Application.Run(); } finally { window.DestroyHandle(); }
        }
    }

    void Send(int value) {
        packet[0] = (byte)value;
        packet[1] = (byte)(value >> 8);
        output.Write(packet, 0, packet.Length);
        output.Flush();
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
                    int id = (flags & 4) != 0 ? 0x145 : scan | ((flags & 2) << 6);
                    Send(id | ((flags & 1) << 9));
                    if (id == 0x145 && (flags & 1) == 0) Send(id | 512);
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
var pending_byte := -1

func start() -> void:
	if OS.get_name() != "Windows" or DisplayServer.get_name() == "headless":
		return
	var executable := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	var encoded := Marshalls.raw_to_base64((HELPER % OS.get_process_id()).to_utf16_buffer())
	runner = OS.execute_with_pipe(executable, ["-NoProfile", "-NonInteractive", "-EncodedCommand", encoded], false)

func poll() -> PackedInt32Array:
	var events := PackedInt32Array()
	if runner.is_empty():
		return events
	var pipe: FileAccess = runner.stdio
	for byte in pipe.get_buffer(4096):
		if pending_byte < 0:
			pending_byte = byte
			continue
		var packet := pending_byte | (byte << 8)
		pending_byte = -1
		if packet == 0:
			ready = true
		else:
			events.append(packet)
	if not OS.is_process_running(runner.pid):
		runner = {}
		ready = false
		pending_byte = -1
	return events

func stop() -> void:
	if not runner.is_empty():
		OS.kill(runner.pid)
	runner = {}
	ready = false
	pending_byte = -1
