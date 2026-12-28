extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m11_codex_bridge.gd
## Mount the existing book; the host's modal pauses simulation without
## changing the player's explicit pause toggle, clock, speed or wallet.
const Book=preload("res://scripts/garden_guard/m13/generated/core/campaign_codex/book.gd")

static func open(app, back:Callable=Callable())->void:
	if app==null or not app.model.has_method("m11_active") or not app.model.m11_active():return
	if app.modal.get_node_or_null("AdventureHandbook")!=null:return
	# reset_modal destroys the old page and its controls. Capture a WeakRef
	# instead of the Control itself: GDScript checks every lambda capture
	# before entering the body (even when a parent-page callback is present).
	var old_focus:Control=app.get_viewport().gui_get_focus_owner()
	var focus_ref:WeakRef=weakref(old_focus) if is_instance_valid(old_focus) else null
	var manage:bool=app.garden_idle()
	var session=app.model
	var settings:Dictionary=session.state.settings
	app.reset_modal(app.root)
	var shade:=ColorRect.new()
	shade.color=Color(.13,.10,.08,.55)
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.modal.add_child(shade)
	var book:=Book.new()
	book.name="AdventureHandbook"
	book.reduced_motion=bool(settings.get("reduced_motion",false))
	book.large_type=bool(settings.get("large_text",false))
	book.catalog.bind_m11(session)
	var host_ref:WeakRef=weakref(app)
	var book_ref:WeakRef=weakref(book)
	var leave:=func():
		var host=host_ref.get_ref()
		var current=book_ref.get_ref()
		# Close and back can be addressed by either the toolbar or Escape.
		# A removed page cannot close or restore over a newer modal.
		if not is_instance_valid(host) or not is_instance_valid(current) or current.get_parent()!=host.modal:return
		if back.is_valid():back.call()
		elif manage:
			host.close_modal()
			host.open_manage_center("codex")
		else:
			host.close_modal()
			var focus:Control=focus_ref.get_ref() if focus_ref!=null else null
			if is_instance_valid(focus) and focus.is_inside_tree() and focus.is_visible_in_tree() and not focus.is_queued_for_deletion():focus.grab_focus.call_deferred()
	app.modal_back=leave
	book.close_requested.connect(leave,CONNECT_ONE_SHOT)
	app.modal.add_child(book)
	book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,14)
	book.finder.grab_focus()
