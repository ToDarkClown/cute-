extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
var assertions=0
var failures=[]
var app: Node
func check(ok: bool,message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func frames() -> void:
	await process_frame;await process_frame;await process_frame
func _initialize() -> void:call_deferred("run")
func click(p: Vector2) -> void:
	var motion=InputEventMouseMotion.new();motion.position=p;root.push_input(motion,true)
	var event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.position=p;event.pressed=true;root.push_input(event,true);event.pressed=false;root.push_input(event,true);await frames()
func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_editor_"+name+".png")
func run() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate();app.store.folder="user://editor_player";root.add_child(app);await frames()
	app.close_modal();app.model.state=app.model.fresh();app.model.start_mission(false,"G001");app.main_view.rebuild();app.paused=true
	app.open_editor("G001");await frames();var editor=app.editor_layer
	check(editor!=null and editor.visible and not app.main_view.visible,"editor opens without mutating battle")
	check(editor.draft.id=="G001" and editor.selector.item_count==100,"100 editable entries")
	await shot("initial")
	var path=editor.draft.recipe.variants[0].paths[0].duplicate(true)
	editor.tool="path";editor.draft.recipe.variants[0].paths[0]=[];editor.changed()
	for cell in path:await click(Vector2(20,90)+Vector2(60+56*cell[0],88+56*cell[1])*800.0/960.0)
	check(editor.draft.recipe.variants[0].paths[0]==path,"native map clicks redraw an exact orthogonal path")
	editor.tool="move";var point=path[1];var from=Vector2(20,90)+Vector2(60+56*point[0],88+56*point[1])*800.0/960.0;var to=from+Vector2(0,56*800.0/960.0)
	var down=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.position=from;down.pressed=true;root.push_input(down,true)
	var motion=InputEventMouseMotion.new();motion.position=to;motion.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(motion,true)
	down.position=to;down.pressed=false;root.push_input(down,true);await frames()
	check(editor.draft.recipe.variants[0].paths[0]!=path,"native drag moves a road vertex")
	editor.undo();await frames();check(editor.draft.recipe.variants[0].paths[0]==path,"road drag is undoable")
	editor.load_level("G001");editor.rebuild();await frames()
	var old=editor.draft.initial_food;editor.draft.initial_food=old+1;editor.changed()
	check(editor.dirty and not editor.undo_button.disabled,"editing enables undo immediately")
	await click(Vector2(70,666));check(editor.draft.initial_food==old and not editor.dirty,"native GUI undo restores data")
	await click(Vector2(220,666));check(editor.draft.initial_food==old+1,"native GUI redo restores data")
	check(editor.save_map(),"first override saves: "+app.model.campaign.error)
	editor.draft.initial_food=old+2;editor.changed();check(editor.save_map(),"second override replaces atomically and keeps backup: "+app.model.campaign.error)
	check(FileAccess.file_exists(app.model.Campaign.OVERRIDES+".bak"),"override backup exists")
	var reloaded=app.model.Campaign.new();check(reloaded.levels.G001.initial_food==old+2,"custom map persists across reload")
	var saved=editor.draft.duplicate(true);var snapshot=app.model.state.battle.duplicate(true)
	check(snapshot.campaign_snapshot.level.initial_food==old,"editing does not rewrite current battle snapshot")
	check(app.store.valid(app.model.state),"active old snapshot remains valid after editing catalog: "+app.store.error)
	var exported="user://one_map.json";check(editor.export_one(exported),"export one editable JSON")
	check(editor.import_file(exported) and editor.draft==saved,"import roundtrip exact")
	var folder="user://all_maps";DirAccess.make_dir_recursive_absolute(folder);check(editor.export_all(folder),"export all 100 files")
	var files=DirAccess.get_files_at(folder);check(files.size()==100,"100 independent JSON files exported")
	editor.draft.recipe.variants[0].paths[0]=[[0,1],[14,7]];editor.changed()
	check(not editor.save_map() and "横向或纵向" in editor.status.text,"diagonal road fails visibly and does not save")
	check(app.model.campaign.levels.G001==saved,"invalid edit cannot overwrite good map")
	editor.draft=saved.duplicate(true);editor.changed();editor.rebuild();await frames()
	var player=app.model.state.duplicate(true);app.start_editor_test(editor.draft);await frames()
	check(not app.editor_test_backup.is_empty() and not editor.visible and app.main_view.visible,"editor validation enters isolated play")
	check(app.model.state.battle.food==old+2 and app.model.state.battle.level=="G001","test uses unswapped edited parameters")
	app.model.farm(0);app.model.place("bigmouth",0);app.start_or_resume();await frames()
	check(app.model.state.battle.phase=="battle" and not app.modal_open,"one click starts edited map")
	await shot("validation")
	app.open_editor("G001");await frames();check(app.model.state==player and app.editor_test_backup.is_empty(),"return restores exact player state")
	check(editor.visible,"returns to the same draft")
	editor.load_level("G100");editor.rebuild();await frames()
	check(editor.draft.recipe.variants[0].paths.size()==4,"late map editor supports four routes")
	await shot("late")
	var bad=app.model.state.duplicate(true);bad.battle.campaign_snapshot={"level":[]};check(not app.store.valid(bad),"malformed snapshot rejected without engine crash")
	bad=app.model.state.duplicate(true);bad.battle.campaign_snapshot.level.recipe.variants[0].paths[0][0]=[99,99];check(not app.store.valid(bad),"out-of-grid snapshot rejected")
	app.close_editor();await frames();check(app.modal_open and app.main_view.visible,"closing editor returns to chapter grid")
	app.campaign_view.show_chapter(9);await frames();await shot("chapter10")
	check(app.campaign_view.chapter==9,"last chapter renders directly")
	app.close_modal();app.audio.stop_all()
	var report={"assertions":assertions,"failures":failures,"manual_play_performed":false};var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close();print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
