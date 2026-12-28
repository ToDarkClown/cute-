extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m2_g134_face_window.gd
## One feathered ink window on the few foreground pixels that actually cover
## a second partner's face. The shop keeps ownership of CanvasItem.material:
## use a per-render-item override only, never mutate/replace the outfit asset.
const DECL:="""
varying vec2 m2_local;
uniform vec4 m2_face0;
uniform vec4 m2_face1;
uniform float m2_weight0;
uniform float m2_weight1;
float m2_window(vec4 oval,float weight){
	if(weight<=0.0){return 0.0;}
	vec2 d=(m2_local-oval.xy)/max(oval.zw,vec2(0.001));
	return weight*(1.0-smoothstep(0.23,1.03,dot(d,d)));
}
"""
const APPLY:="""
	COLOR.a*=1.0-max(m2_window(m2_face0,m2_weight0),m2_window(m2_face1,m2_weight1));
"""
const EMPTY:="shader_type canvas_item;\nvoid vertex() {}\nvoid fragment() {}"
var variants:Dictionary={}
var bindings:Dictionary={}
var active_count:=0

func release(node)->void:
	if not is_instance_valid(node):return
	var id:int=node.get_instance_id()
	if not bindings.has(id) or not bindings[id].get("active",false):return
	var original:Material=node.material
	RenderingServer.canvas_item_set_material(node.get_canvas_item(),original.get_rid() if original else RID())
	bindings[id].active=false

func sweep()->void:
	for id in bindings.keys():
		if not is_instance_id_valid(id):bindings.erase(id)

func clear()->void:
	for id:int in bindings.keys():
		if is_instance_id_valid(id):release(instance_from_id(id))
	bindings.clear()
	active_count=0

func variant(original:Material)->Dictionary:
	var sid:=0
	var source:=EMPTY
	var params:Array=[]
	if original!=null:
		if not original is ShaderMaterial:return {}
		var src:Shader=original.shader
		if src==null:return {}
		sid=src.get_instance_id()
		if variants.has(sid):return variants[sid]
		source=src.code.strip_edges()
		# Only the two project-owned battle finishes have known layouts. An
		# unrelated future effect always wins instead of being silently lost.
		if src.resource_path=="res://scripts/garden_guard/s7_character_finish.gdshader":
			params=["body","extent","shade","sheen"]
		elif source.contains("uniform sampler2D region_mask") and source.contains("uniform float dye_strength"):
			params=["region_mask","replacement","dye_strength","cloth_lighting"]
		else:return {}
	elif variants.has(0):return variants[0]
	if not source.begins_with("shader_type canvas_item;") or not source.contains("void vertex() {") or not source.ends_with("}"):return {}
	var code:=source.replace("shader_type canvas_item;","shader_type canvas_item;"+DECL)
	code=code.replace("void vertex() {","void vertex() { m2_local=VERTEX; ")
	# Both authored fragments are last and neither returns early.
	code=code.left(code.length()-1)+APPLY+"}"
	var shader:=Shader.new()
	shader.code=code
	var info:Dictionary={"shader":shader,"params":params}
	variants[sid]=info
	return info

func bind(node:Node2D,to_board:Transform2D,contacts:Array,cap:bool)->void:
	if not is_instance_valid(node):return
	if contacts.is_empty():release(node);return
	var original:Material=node.material
	var id:=node.get_instance_id()
	var item:Dictionary=bindings.get(id,{})
	if item.is_empty() or item.original!=original:
		var info:=variant(original)
		if info.is_empty():release(node);return
		var new_material:=ShaderMaterial.new()
		new_material.shader=info.shader
		item={"ink":new_material,"original":original,"params":info.params,"active":false}
		bindings[id]=item
	var ink:ShaderMaterial=item.ink
	# The palette's mask can change with the current clip.
	var src_material:=original as ShaderMaterial
	if src_material!=null:
		for key in item.params:
			ink.set_shader_parameter(key,src_material.get_shader_parameter(key))
	contacts.sort_custom(func(a,b):return a.share>b.share)
	for i in 2:
		var oval:=Vector4.ZERO
		var weight:=0.0
		if i<contacts.size():
			var hit:Dictionary=contacts[i]
			var window:Rect2=to_board.affine_inverse()*Rect2(hit.face)
			var center:=window.get_center()
			var size:=window.size*.64
			oval=Vector4(center.x,center.y,size.x,size.y)
			weight=smoothstep(.045,.34,float(hit.share))*(.78 if cap else .70)
		ink.set_shader_parameter("m2_face"+str(i),oval)
		ink.set_shader_parameter("m2_weight"+str(i),weight)
	RenderingServer.canvas_item_set_material(node.get_canvas_item(),ink.get_rid())
	item.active=true
	active_count+=1
