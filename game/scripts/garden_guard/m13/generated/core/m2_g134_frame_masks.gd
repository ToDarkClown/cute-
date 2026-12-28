extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m2_g134_frame_masks.gd
## G134 laboratory only. Sample alpha on a modest 24x24 lattice once per
## unique source rectangle. All following tests use the packed bit rows.
## The GPU is never read per animation frame: one read per shared source atlas,
## even for alternate outfits or the longneck's extra attack frames.
const N := 24
var sources:Dictionary={}
var shapes:Dictionary={}
var by_region:Dictionary={}
var image_reads:=0
var built_shapes:=0

func shape(tex:Texture2D)->Dictionary:
	if tex==null:return {}
	var id:=tex.get_instance_id()
	if shapes.has(id):return shapes[id]
	var source:=tex
	var rect:=Rect2i(Vector2i.ZERO,Vector2i(tex.get_size()))
	if tex is AtlasTexture:
		source=tex.atlas
		rect=Rect2i(tex.region)
	if source==null or rect.size.x<1 or rect.size.y<1:return {}
	var sid:=source.get_instance_id()
	var table:Dictionary=by_region.get_or_add(sid,{})
	if table.has(rect):
		shapes[id]=table[rect]
		return shapes[id]
	if not sources.has(sid):
		var im:=source.get_image()
		if im!=null and im.is_compressed() and im.decompress()!=OK:im=null
		sources[sid]=im
		image_reads+=1
	var im:Image=sources[sid]
	if im==null or im.is_empty() or rect.end.x>im.get_width() or rect.end.y>im.get_height():
		shapes[id]={}
		return {}
	var rows:=PackedInt32Array()
	rows.resize(N)
	var left:=N
	var top:=N
	var right:=0
	var bottom:=0
	for y in N:
		var iy:=rect.position.y+mini(rect.size.y-1,floori((y+.5)*rect.size.y/N))
		var mask:=0
		for x in N:
			var ix:=rect.position.x+mini(rect.size.x-1,floori((x+.5)*rect.size.x/N))
			if im.get_pixel(ix,iy).a<.18:continue
			mask|=1<<x
			left=mini(left,x);top=mini(top,y);right=maxi(right,x+1);bottom=maxi(bottom,y+1)
		rows[y]=mask
	if right<=left or bottom<=top:
		shapes[id]={}
		return {}
	var size:=Vector2(rect.size)
	var clipped:=Rect2(Vector2(left,top)*size/N,Vector2(right-left,bottom-top)*size/N)
	var data:Dictionary={"rows":rows,"trim":clipped,"size":size}
	shapes[id]=data;table[rect]=data
	built_shapes+=1
	return data

func frame(s:AnimatedSprite2D)->Texture2D:
	var fs:=s.sprite_frames
	if fs==null or not fs.has_animation(s.animation) or s.frame>=fs.get_frame_count(s.animation):return null
	return fs.get_frame_texture(s.animation,s.frame)

func part(tex:Texture2D,xform:Transform2D,offset:Vector2,centered:bool,flip_h:bool,flip_v:bool)->Dictionary:
	var data:=shape(tex)
	if data.is_empty():return {}
	var dim:Vector2=data["size"]
	var start:=offset-(dim*.5 if centered else Vector2.ZERO)
	var pixel_to_board:=xform*Transform2D(Vector2(-1 if flip_h else 1,0),Vector2(0,-1 if flip_v else 1),
		start+Vector2(dim.x if flip_h else 0.0,dim.y if flip_v else 0.0))
	if absf(pixel_to_board.determinant())<.0001:return {}
	return {"data":data,"map":pixel_to_board,"inv":pixel_to_board.affine_inverse(),"bounds":pixel_to_board*Rect2(data.trim)}

static func ink_at(piece:Dictionary,xy:Vector2)->bool:
	if piece.is_empty():return false
	var pt:Vector2=(piece.inv as Transform2D)*xy
	var size:Vector2=piece.data["size"]
	var x:=floori(pt.x/size.x*N)
	var y:=floori(pt.y/size.y*N)
	if x<0 or y<0 or x>=N or y>=N:return false
	return (int(piece.data.rows[y])&(1<<x))!=0
