extends SceneTree
var presses = 0
func _initialize() -> void:
	call_deferred("setup")
func setup() -> void:
	var win = root
	win.title = "Garden Guard input probe"
	win.size = Vector2i(800,400)
	var area = DisplayServer.screen_get_usable_rect()
	win.position = area.end-Vector2i(700,370)
	var color = ColorRect.new(); color.color = Color("d7e3ea"); color.size = Vector2(800,400); win.add_child(color)
	var button = Button.new(); button.text = "Click-through probe: 0"; button.position = Vector2(100,0); button.size = Vector2(600,80); win.add_child(button)
	button.pressed.connect(func(): presses += 1; button.text = "Click-through probe: %d" % presses)
	var line = LineEdit.new(); line.position = Vector2(100,110); line.size = Vector2(600,50); line.placeholder_text = "Keyboard focus probe"; win.add_child(line)
	var label = Label.new(); label.position = Vector2(40,220); label.text = "Local S1 input verification only"; win.add_child(label)
