#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>

// This private window owns the raw-input subscription for the companion.
// The host process is separate so Godot keeps its own mouse registration.
enum {
    CAPTURE_COMMAND = WM_APP + 1,
    CAPTURE_STARTED = 1024,
    CAPTURE_STOPPED = 1025,
    CAPTURE_FAILED = 1026,
    MOUSE_PACKET = 2048
};

typedef struct {
    HANDLE input;
    HANDLE output;
    HWND window;
    BOOL listening;
} Capture;

static BOOL send_packet(Capture *capture, uint16_t packet) {
    DWORD written;
    return WriteFile(capture->output, &packet, sizeof packet, &written, NULL)
        && written == sizeof packet;
}

static BOOL set_listening(Capture *capture, BOOL enabled) {
    if (enabled == capture->listening) return TRUE;

    DWORD flags = enabled ? RIDEV_INPUTSINK : RIDEV_REMOVE;
    HWND target = enabled ? capture->window : NULL;
    RAWINPUTDEVICE devices[] = {
        {1, 6, flags, target},
        {1, 2, flags, target}
    };
    if (!RegisterRawInputDevices(devices, ARRAYSIZE(devices), sizeof devices[0])) return FALSE;
    capture->listening = enabled;
    return TRUE;
}

static void read_input(Capture *capture, HRAWINPUT handle) {
    RAWINPUT input;
    UINT size = sizeof input;
    UINT read = GetRawInputData(handle, RID_INPUT, &input, &size, sizeof input.header);
    if (read == (UINT)-1 || read < sizeof input.header) return;

    if (input.header.dwType == RIM_TYPEKEYBOARD &&
        read >= FIELD_OFFSET(RAWINPUT, data) + sizeof input.data.keyboard) {
        RAWKEYBOARD key = input.data.keyboard;
        if (key.MakeCode == 0 || key.MakeCode >= 128 || key.VKey == 255) return;
        uint16_t code = (key.Flags & RI_KEY_E1) ? 0x145 : key.MakeCode | ((key.Flags & RI_KEY_E0) << 6);
        send_packet(capture, code | ((key.Flags & RI_KEY_BREAK) << 9));
        if (code == 0x145 && !(key.Flags & RI_KEY_BREAK)) send_packet(capture, code | 512);
    } else if (input.header.dwType == RIM_TYPEMOUSE &&
               read >= FIELD_OFFSET(RAWINPUT, data) + sizeof input.data.mouse) {
        RAWMOUSE mouse = input.data.mouse;
        uint16_t activity = mouse.usButtonFlags & 0x3f;
        if (mouse.usButtonFlags & RI_MOUSE_WHEEL) {
            SHORT wheel = (SHORT)mouse.usButtonData;
            if (wheel != 0) activity |= wheel > 0 ? 0x40 : 0x80;
        }
        if (activity != 0) send_packet(capture, MOUSE_PACKET | activity);
    }
}

static LRESULT CALLBACK handle_message(HWND window, UINT message, WPARAM wparam, LPARAM lparam) {
    if (message == WM_NCCREATE) {
        const CREATESTRUCTW *params = (const CREATESTRUCTW *)lparam;
        SetWindowLongPtrW(window, GWLP_USERDATA, (LONG_PTR)params->lpCreateParams);
    }
    Capture *capture = (Capture *)GetWindowLongPtrW(window, GWLP_USERDATA);
    if (capture != NULL && message == CAPTURE_COMMAND) {
        BOOL enabled = wparam == 1;
        int packet = set_listening(capture, enabled)
            ? (enabled ? CAPTURE_STARTED : CAPTURE_STOPPED) : CAPTURE_FAILED;
        if (!send_packet(capture, (uint16_t)packet)) PostQuitMessage(0);
        return 0;
    }
    if (capture != NULL && message == WM_INPUT && capture->listening)
        read_input(capture, (HRAWINPUT)lparam);
    if (message == WM_CLOSE) {
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcW(window, message, wparam, lparam);
}

static DWORD WINAPI read_commands(LPVOID context) {
    const Capture *capture = context;
    uint8_t command;
    DWORD read;
    while (ReadFile(capture->input, &command, 1, &read, NULL) && read == 1) {
        if (!PostMessageW(capture->window, CAPTURE_COMMAND, command, 0)) return 0;
    }
    PostMessageW(capture->window, WM_CLOSE, 0, 0);
    return 0;
}

__declspec(dllexport) void CALLBACK RunCaptureW(HWND owner, HINSTANCE module, LPWSTR args, int show) {
    (void)owner;
    (void)args;
    (void)show;
    Capture capture = {
        .input = GetStdHandle(STD_INPUT_HANDLE),
        .output = GetStdHandle(STD_OUTPUT_HANDLE)
    };
    if (capture.input == NULL || capture.input == INVALID_HANDLE_VALUE ||
        capture.output == NULL || capture.output == INVALID_HANDLE_VALUE) return;

    const WCHAR *name = L"GardenGuardTypingCapture";
    WNDCLASSW window_class = {.lpfnWndProc = handle_message, .hInstance = module, .lpszClassName = name};
    if (!RegisterClassW(&window_class)) return;
    capture.window = CreateWindowExW(0, name, L"", 0, 0, 0, 0, 0, HWND_MESSAGE, NULL, module, &capture);
    if (capture.window != NULL && send_packet(&capture, 0)) {
        HANDLE thread = CreateThread(NULL, 0, read_commands, &capture, 0, NULL);
        if (thread != NULL) {
            MSG message;
            while (GetMessageW(&message, NULL, 0, 0) > 0) DispatchMessageW(&message);
            CancelSynchronousIo(thread);
            WaitForSingleObject(thread, INFINITE);
            CloseHandle(thread);
        }
    }
    set_listening(&capture, FALSE);
    if (capture.window != NULL) DestroyWindow(capture.window);
    UnregisterClassW(name, module);
}

#include "gdextension_interface.h"
#include <stdlib.h>
#include <wchar.h>

typedef struct {
    HANDLE process;
    HANDLE commands;
    HANDLE packets;
} Worker;

static void stop_worker(Worker *worker) {
    if (worker->process != NULL) {
        CloseHandle(worker->commands);
        CloseHandle(worker->packets);
        if (WaitForSingleObject(worker->process, 0) == WAIT_TIMEOUT)
            TerminateProcess(worker->process, 0);
        CloseHandle(worker->process);
        *worker = (Worker){0};
    }
}

static int64_t start_worker(Worker *worker) {
    if (worker->process != NULL) return GetProcessId(worker->process);
    HMODULE library;
    WCHAR dll_path[32768];
    WCHAR rundll_path[MAX_PATH];
    if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                            (LPCWSTR)(uintptr_t)&RunCaptureW, &library)) return 0;
    DWORD length = GetModuleFileNameW(library, dll_path, ARRAYSIZE(dll_path));
    if (length == 0 || length >= ARRAYSIZE(dll_path)) return 0;
    UINT system_length = GetSystemDirectoryW(rundll_path, ARRAYSIZE(rundll_path));
    if (system_length == 0 || system_length + ARRAYSIZE(L"\\rundll32.exe") >= ARRAYSIZE(rundll_path)) return 0;
    wcscat(rundll_path, L"\\rundll32.exe");
    WCHAR command[32768];
    if (swprintf(command, ARRAYSIZE(command), L"\"%ls\" \"%ls\",RunCaptureW", rundll_path, dll_path) < 0) return 0;

    HANDLE child_input = NULL, parent_input = NULL, child_output = NULL, parent_output = NULL, child_error = NULL;
    SECURITY_ATTRIBUTES security = {.nLength = sizeof security, .bInheritHandle = TRUE};
    STARTUPINFOEXW startup = {.StartupInfo.cb = sizeof startup};
    PROCESS_INFORMATION process = {0};
    SIZE_T attribute_size = 0;
    BOOL initialized = FALSE;
    InitializeProcThreadAttributeList(NULL, 1, 0, &attribute_size);
    startup.lpAttributeList = malloc(attribute_size);

    if (startup.lpAttributeList == NULL ||
        !InitializeProcThreadAttributeList(startup.lpAttributeList, 1, 0, &attribute_size)) goto finish;
    initialized = TRUE;
    if (!CreatePipe(&child_input, &parent_input, &security, 0) ||
        !CreatePipe(&parent_output, &child_output, &security, 0)) goto finish;
    child_error = CreateFileW(L"NUL", GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE,
                              &security, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
    if (child_error == INVALID_HANDLE_VALUE) goto finish;
    HANDLE inherited[] = {child_input, child_output, child_error};
    if (!UpdateProcThreadAttribute(startup.lpAttributeList, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST,
                                  inherited, sizeof inherited, NULL, NULL)) goto finish;
    startup.StartupInfo.dwFlags = STARTF_USESTDHANDLES;
    startup.StartupInfo.hStdInput = child_input;
    startup.StartupInfo.hStdOutput = child_output;
    startup.StartupInfo.hStdError = child_error;
    if (CreateProcessW(rundll_path, command, NULL, NULL, TRUE, EXTENDED_STARTUPINFO_PRESENT | CREATE_NO_WINDOW,
                       NULL, NULL, &startup.StartupInfo, &process)) {
        *worker = (Worker){process.hProcess, parent_input, parent_output};
        parent_input = NULL;
        parent_output = NULL;
        CloseHandle(process.hThread);
    }

finish:
    if (initialized) DeleteProcThreadAttributeList(startup.lpAttributeList);
    free(startup.lpAttributeList);
    if (child_error != NULL && child_error != INVALID_HANDLE_VALUE) CloseHandle(child_error);
    if (child_input != NULL) CloseHandle(child_input);
    if (child_output != NULL) CloseHandle(child_output);
    if (parent_input != NULL) CloseHandle(parent_input);
    if (parent_output != NULL) CloseHandle(parent_output);
    return process.dwProcessId;
}

enum { WORKER_READ = -1, WORKER_START = 2 };

static int64_t exchange(Worker *worker, int64_t command) {
    if (command == WORKER_START) return start_worker(worker);
    if (worker->process == NULL) return -2;

    DWORD bytes;
    if (command == WORKER_READ) {
        if (!PeekNamedPipe(worker->packets, NULL, 0, NULL, &bytes, NULL)) return -2;
        if (bytes < sizeof(uint16_t))
            return WaitForSingleObject(worker->process, 0) == WAIT_TIMEOUT ? -1 : -2;

        uint16_t packet;
        if (!ReadFile(worker->packets, &packet, sizeof packet, &bytes, NULL) || bytes != sizeof packet)
            return -2;
        return packet;
    }
    if (command != 0 && command != 1) return -2;
    uint8_t enabled = (uint8_t)command;
    return WriteFile(worker->commands, &enabled, sizeof enabled, &bytes, NULL) && bytes == sizeof enabled ? 0 : -2;
}

// Native class adapter. Object instances are constructed and freed by the Godot-side service.
typedef void *GodotNameStorage;

static GDExtensionClassLibraryPtr godot_library;
static GodotNameStorage worker_name, parent_name;
static GDExtensionInterfaceClassdbConstructObject2 construct_object;
static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 register_class;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
static GDExtensionInterfaceStringNameNewWithLatin1Chars make_name;
static GDExtensionInterfaceStringNewWithUtf8Chars make_string;
static GDExtensionInterfaceVariantGetType variant_type;
static GDExtensionPtrDestructor destroy_name, destroy_string;
static GDExtensionTypeFromVariantConstructorFunc to_int;
static GDExtensionVariantFromTypeConstructorFunc from_int;

static GDExtensionObjectPtr create_worker(void *userdata, GDExtensionBool notify) {
    (void)userdata;
    (void)notify;
    Worker *worker = calloc(1, sizeof *worker);
    if (worker == NULL) return NULL;
    GDExtensionObjectPtr object = construct_object(&parent_name);
    set_instance(object, &worker_name, worker);
    return object;
}

static void free_worker(void *userdata, GDExtensionClassInstancePtr instance) {
    (void)userdata;
    stop_worker(instance);
    free(instance);
}

static void exchange_call(void *userdata, GDExtensionClassInstancePtr instance, const GDExtensionConstVariantPtr *args,
                          GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
    (void)userdata;
    int64_t value = -2;
    if (count != 1) {
        error->error = count < 1 ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
        error->expected = 1;
    } else if (variant_type(args[0]) != GDEXTENSION_VARIANT_TYPE_INT) {
        error->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
        error->argument = 0;
        error->expected = GDEXTENSION_VARIANT_TYPE_INT;
    } else {
        int64_t command;
        to_int(&command, (GDExtensionVariantPtr)args[0]);
        value = exchange(instance, command);
        error->error = GDEXTENSION_CALL_OK;
    }
    from_int(result, &value);
}

static void exchange_ptrcall(void *userdata, GDExtensionClassInstancePtr instance,
                             const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
    (void)userdata;
    *(int64_t *)result = exchange(instance, *(const int64_t *)args[0]);
}

static void initialize(void *userdata, GDExtensionInitializationLevel level) {
    (void)userdata;
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    make_name(&worker_name, "GardenGuardTypingWorker", FALSE);
    make_name(&parent_name, "Object", FALSE);
    const GDExtensionClassCreationInfo6 type = {
        .is_exposed = TRUE,
        .create_instance_func = create_worker,
        .free_instance_func = free_worker
    };
    register_class(godot_library, &worker_name, &parent_name, &type);

    GodotNameStorage method_name, argument_name, empty_name, empty_string;
    make_name(&method_name, "exchange", FALSE);
    make_name(&argument_name, "command", FALSE);
    make_name(&empty_name, "", FALSE);
    make_string(&empty_string, "");
    GDExtensionPropertyInfo argument = {
        .type = GDEXTENSION_VARIANT_TYPE_INT, .name = &argument_name,
        .class_name = &empty_name, .hint_string = &empty_string
    };
    GDExtensionPropertyInfo result = argument;
    result.name = &empty_name;
    GDExtensionClassMethodArgumentMetadata argument_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64;
    const GDExtensionClassMethodInfo method = {
        .name = &method_name,
        .call_func = exchange_call,
        .ptrcall_func = exchange_ptrcall,
        .method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT,
        .has_return_value = TRUE,
        .return_value_info = &result,
        .return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64,
        .argument_count = 1,
        .arguments_info = &argument,
        .arguments_metadata = &argument_metadata
    };
    register_method(godot_library, &worker_name, &method);
    destroy_string(&empty_string);
    destroy_name(&empty_name);
    destroy_name(&argument_name);
    destroy_name(&method_name);
}

static void deinitialize(void *userdata, GDExtensionInitializationLevel level) {
    (void)userdata;
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    unregister_class(godot_library, &worker_name);
    destroy_name(&worker_name);
    destroy_name(&parent_name);
}

__declspec(dllexport) GDExtensionBool typing_capture_init(GDExtensionInterfaceGetProcAddress get_proc,
            GDExtensionClassLibraryPtr library, GDExtensionInitialization *init) {
    godot_library = library;
    construct_object = (GDExtensionInterfaceClassdbConstructObject2)get_proc("classdb_construct_object2");
    set_instance = (GDExtensionInterfaceObjectSetInstance)get_proc("object_set_instance");
    register_class = (GDExtensionInterfaceClassdbRegisterExtensionClass6)get_proc("classdb_register_extension_class6");
    unregister_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get_proc("classdb_unregister_extension_class");
    register_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get_proc("classdb_register_extension_class_method");
    make_name = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get_proc("string_name_new_with_latin1_chars");
    make_string = (GDExtensionInterfaceStringNewWithUtf8Chars)get_proc("string_new_with_utf8_chars");
    variant_type = (GDExtensionInterfaceVariantGetType)get_proc("variant_get_type");
    GDExtensionInterfaceVariantGetPtrDestructor get_destroy = (GDExtensionInterfaceVariantGetPtrDestructor)get_proc("variant_get_ptr_destructor");
    destroy_name = get_destroy(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    destroy_string = get_destroy(GDEXTENSION_VARIANT_TYPE_STRING);
    GDExtensionInterfaceGetVariantToTypeConstructor get_to = (GDExtensionInterfaceGetVariantToTypeConstructor)get_proc("get_variant_to_type_constructor");
    GDExtensionInterfaceGetVariantFromTypeConstructor get_from = (GDExtensionInterfaceGetVariantFromTypeConstructor)get_proc("get_variant_from_type_constructor");
    to_int = get_to(GDEXTENSION_VARIANT_TYPE_INT);
    from_int = get_from(GDEXTENSION_VARIANT_TYPE_INT);
    init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    init->userdata = NULL;
    init->initialize = initialize;
    init->deinitialize = deinitialize;
    return TRUE;
}
