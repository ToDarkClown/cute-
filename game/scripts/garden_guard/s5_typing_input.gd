extends RefCounted

# The Windows DLL hosts a separate Raw Input message loop. It sends physical
# key/button transitions only when this mode asks to subscribe.
const WORKER_CLASS := &"GardenGuardTypingWorker"
const READ_PACKET := -1
const START_WORKER := 2
const NO_PACKET := -1
const WORKER_EXITED := -2
const CAPTURE_STARTED := 1024
const CAPTURE_STOPPED := 1025
const CAPTURE_FAILED := 1026
const MOUSE_PACKET := 2048

var worker: Object
var launcher: Thread
var process_id := 0
var prepared := false
var ready := false
var failed := false
var requested := false
var sent_active := false
var commands_pending := 0

func supported() -> bool:
	return DisplayServer.get_name() != "headless" and ClassDB.class_exists(WORKER_CLASS)

func prepare() -> void:
	if not supported() or launcher != null or worker != null:
		return
	worker = ClassDB.instantiate(WORKER_CLASS)
	# Even the native process launch stays off the frame thread.
	launcher = Thread.new()
	failed = launcher.start(worker.exchange.bind(START_WORKER)) != OK
	if failed:
		launcher = null
		stop()

func set_active(active: bool) -> void:
	if active and worker == null:
		prepare()
	if active == requested or worker == null:
		return
	requested = active
	ready = false
	send_subscription()

func send_subscription() -> void:
	if not prepared or requested == sent_active:
		return
	if worker.exchange(int(requested)) == 0:
		sent_active = requested
		commands_pending += 1
	else:
		stop()
		failed = true

func poll() -> PackedInt32Array:
	var events := PackedInt32Array()
	if launcher != null:
		if launcher.is_alive():
			return events
		process_id = launcher.wait_to_finish()
		launcher = null
		if process_id == 0:
			stop()
			failed = true
	if worker == null:
		return events
	for i in range(2048):
		var packet: int = worker.exchange(READ_PACKET)
		if packet == NO_PACKET:
			break
		if packet == WORKER_EXITED or packet == CAPTURE_FAILED:
			stop()
			failed = true
			break
		if packet == 0:
			prepared = true
		elif packet == CAPTURE_STARTED or packet == CAPTURE_STOPPED:
			commands_pending = maxi(0, commands_pending - 1)
			ready = commands_pending == 0 and requested and packet == CAPTURE_STARTED
		elif ready:
			events.append(packet)
	if prepared:
		send_subscription()
	return events

func stop() -> void:
	if launcher != null:
		launcher.wait_to_finish()
		launcher = null
	if worker != null:
		worker.free()
		worker = null
	process_id = 0
	prepared = false
	ready = false
	requested = false
	sent_active = false
	commands_pending = 0
