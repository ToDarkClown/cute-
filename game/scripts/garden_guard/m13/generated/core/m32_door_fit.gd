extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m32_door_fit.gd
## M3-2 only. Source ground contact is measured across the walkable threshold,
## NOT the texture's outside rectangle. Source coordinates are in original PNG pixels.
## A three-band stretch increases the threshold and a moderate enlargement of
## the whole warehouse preserves adjacent foot targets. No new ground decal.
const Terminal=preload("res://scripts/garden_guard/m13/generated/core/m32_terminal_art.gd")
const WIDTH:=54.0
const FRAMES:={
	"spring":[Vector2(147,352),Vector2(178,457)],
	"summer":[Vector2(149,352),Vector2(178,461)],
	"autumn":[Vector2(143,360),Vector2(175,459)],
	"forest":[Vector2(151,356),Vector2(181,463)],
	"snow":[Vector2(131,346),Vector2(158,463)],
	"ancient":[Vector2(164,357),Vector2(187,458)]}
# Axial depth of the original porch/wall joint, measured on the same six default images.
const PORCH_BACK:={"spring":222,"summer":218,"autumn":218,"forest":215,"snow":221,"ancient":235}
static var cache:Dictionary={}
const OUT:=Rect2(1.,1.,958.,537.)
const Q:=2.0

static func project(p:Vector2,wh:Vector2,face:Vector2i)->Vector2:
	if face==Vector2i.RIGHT:return Vector2(wh.x-p.x,p.y)
	if face==Vector2i.DOWN:return Vector2(p.y,wh.x-p.x)
	if face==Vector2i.UP:return Vector2(wh.y-p.y,p.x)
	return p

static func image_for(tex:Texture2D,spec:Dictionary,face:Vector2i,size:Vector2i,short_lip:bool=false)->Dictionary:
	var key:=str([spec.battle_alias,face,size,short_lip])
	if cache.has(key):return cache[key]
	var img:=tex.get_image()
	if img==null:return {}
	if img.is_compressed():img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var cut:=img.get_used_rect()
	var points:Array=FRAMES[spec.theme]
	var top:Vector2=points[0]-Vector2(cut.position);var bottom:Vector2=points[1]-Vector2(cut.position)
	var source:=img.get_region(cut)
	# Resize the original artwork only. Roof and base share the exact same seams.
	# At 2x game resolution the board's normal filtering, not point sampling, finishes the edge.
	var w:=int(size.x*Q);var h:=int(size.y*Q);var span:=roundi(WIDTH*Q)
	var a:=int(top.y);var b:=int(bottom.y);var tail:=cut.size.y-b
	var first:=roundi(float(h-span)*a/maxf(a+tail,1.0))
	var out:=Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
	# Only the entrance/front wall needs the local correction. Blend it into
	# the original roof projection before the rear wall; a dome must stay round.
	var x0:float=maxf(top.x,bottom.x)+32.
	var x1:float=minf(cut.size.x,x0+114.)
	var scaled:=source.duplicate() as Image
	scaled.resize(w,source.get_height(),Image.INTERPOLATE_BILINEAR)
	for x in range(0,w,2):
		var slice:=mini(2,w-x)
		var fade:=smoothstep(x0,x1,float(x)*cut.size.x/w)
		var lo:=roundi(lerpf(first,float(h)*a/cut.size.y,fade))
		var hi:=roundi(lerpf(first+span,float(h)*b/cut.size.y,fade))
		var y:=0
		for band:Array in [[0,a,lo],[a,b-a,hi-lo],[b,tail,h-hi]]:
			var strip:=scaled.get_region(Rect2i(x,band[0],slice,band[1]))
			strip.resize(slice,band[2],Image.INTERPOLATE_BILINEAR)
			out.blit_rect(strip,Rect2i(Vector2i.ZERO,strip.get_size()),Vector2i(x,y))
			y+=int(band[2])
	var wh:=Vector2(size)
	var start:=project(Vector2(top.x*size.x/cut.size.x,first/Q),wh,face)
	var finish:=project(Vector2(bottom.x*size.x/cut.size.x,(first+span)/Q),wh,face)
	if face==Vector2i.RIGHT:out.flip_x()
	elif face.y!=0:
		# For a north/south loading bay turn the SOURCE PORCH, not the whole
		# house. A rotated dome made the supports look like a building on its side.
		# Compress the old porch into the side return while preserving the roof mass.
		var seam:=clampi(int(PORCH_BACK[spec.theme])-cut.position.x,8,cut.size.x-8)
		var body_h:=roundi(h*.97);var return_w:=roundi(7.*Q)
		var back_w:=roundi(float(cut.size.x-seam)/cut.size.y*body_h)
		var full_w:=maxi(back_w+return_w,roundi(82.*Q))
		var shell:=Image.create_empty(full_w,body_h,false,Image.FORMAT_RGBA8)
		var wall:=source.get_region(Rect2i(0,0,seam,cut.size.y))
		wall.resize(return_w,body_h,Image.INTERPOLATE_LANCZOS)
		shell.blit_rect(wall,Rect2i(Vector2i.ZERO,wall.get_size()),Vector2i.ZERO)
		var roof:=source.get_region(Rect2i(seam,0,cut.size.x-seam,cut.size.y))
		roof.resize(full_w-return_w,body_h,Image.INTERPOLATE_LANCZOS)
		shell.blit_rect(roof,Rect2i(Vector2i.ZERO,roof.get_size()),Vector2i(return_w,0))
		var p0:=maxi(0,first-int(9*Q));var p1:=mini(h,first+span+int(10*Q))
		var back_px:=roundi(float(w)*seam/cut.size.x)
		var porch:=out.get_region(Rect2i(0,p0,back_px,p1-p0))
		# Dissolve ONLY the rear join into the shell; leave doorposts/threshold intact.
		for px in range(maxi(0,back_px-9),back_px):
			for py in porch.get_height():
				var col:=porch.get_pixel(px,py)
				col.a*=clampf(float(back_px-px)/9.0,0.,1.)
				porch.set_pixel(px,py,col)
		var pa:=Vector2(top.x*w/cut.size.x,first-p0)
		var pb:=Vector2(bottom.x*w/cut.size.x,first+span-p0)
		var pwh:=Vector2(porch.get_size())
		pa=project(pa,pwh,face);pb=project(pb,pwh,face)
		porch.rotate_90(COUNTERCLOCKWISE if face.y>0 else CLOCKWISE)
		var pcenter:=(pa+pb)*.5
		var margin:=roundi(14.*Q)
		var final:=Image.create_empty(full_w,body_h+margin,false,Image.FORMAT_RGBA8)
		var shell_y:=0 if face.y>0 else margin
		var target:=Vector2(full_w*.5,body_h-4.*Q if face.y>0 else margin+4.*Q)
		var pr:=Vector2i((target-pcenter).round())
		if face.y<0:final.blend_rect(porch,Rect2i(Vector2i.ZERO,porch.get_size()),pr)
		final.blend_rect(shell,Rect2i(Vector2i.ZERO,shell.get_size()),Vector2i(0,shell_y))
		if face.y>0:final.blend_rect(porch,Rect2i(Vector2i.ZERO,porch.get_size()),pr)
		out=final
		start=(pa+Vector2(pr))/Q;finish=(pb+Vector2(pr))/Q
	# Leave a length of real road visible below a north bay. Fold the excess
	# perspective depth of the source front step into six painted pixels:
	# keep its entire silhouette, not a hard crop or a drawn-on ladder.
	if short_lip and face==Vector2i.DOWN:
		var seam_px:=ceili(maxf(start.y,finish.y)*Q)+2
		var tail_h:=out.get_height()-seam_px
		if tail_h>6:
			var slope_end:=out.get_region(Rect2i(0,seam_px,out.get_width(),tail_h))
			slope_end.resize(out.get_width(),6,Image.INTERPOLATE_LANCZOS)
			var packed:=Image.create_empty(out.get_width(),seam_px+6,false,Image.FORMAT_RGBA8)
			packed.blit_rect(out,Rect2i(0,0,out.get_width(),seam_px),Vector2i.ZERO)
			packed.blit_rect(slope_end,Rect2i(Vector2i.ZERO,slope_end.get_size()),Vector2i(0,seam_px))
			out=packed
	var ans:={"image":out,"tex":ImageTexture.create_from_image(out),"size":Vector2(out.get_size())/Q,
		"mouth":[start,finish],"center":(start+finish)*.5,"source_throat":[points[0],points[1]]}
	cache[key]=ans
	return ans

static func solid(v:Dictionary,origin:Vector2,p:Vector2)->bool:
	var i:=Vector2i(((p-origin)*Q).floor())
	var im:Image=v.image
	return i.x>=0 and i.y>=0 and i.x<im.get_width() and i.y<im.get_height() and im.get_pixelv(i).a>=.55

static func cap_samples(lay:Dictionary,d:Dictionary)->Array:
	var end:Vector2=Terminal.point(d.end_cell);var found:Dictionary={}
	for path:Array in lay.paths:
		for i in range(path.size()-1):
			var a:=Vector2i(path[i][0],path[i][1]);var b:=Vector2i(path[i+1][0],path[i+1][1])
			var axis:Vector2i=(b-a).sign()
			var p:=a
			while p!=b:
				var q:=p+axis
				if q==d.end_cell:found[-axis]=true
				if p==d.end_cell:found[axis]=true
				p=q
	var pts:Array=[]
	# Real junctions in the painted graph have no rounded terminal cap.
	if found.size()==1:
		var dir:Vector2=-Vector2(found.keys()[0]);var tangent:=dir.orthogonal()
		for k in 11:
			var angle:float=-PI*.5+PI*k/10.
			for radius:float in [.18,.58,.88]:
				pts.append(end+(tangent*sin(angle)+dir*.60*cos(angle))*27.*radius)
	else:
		# A side-fed loading bay meets a continuous ribbon. Cover the center
		# and slightly beyond it without erasing unrelated arms of the junction.
		for x:float in [-5.,0.,5.]:
			for y:float in [-5.,0.,5.]:pts.append(end+Vector2(x,y))
	return pts

static func fit(lay:Dictionary,id:int,spec:Dictionary,tex:Texture2D)->Dictionary:
	var d:=Terminal.directions(lay,id)
	var face:Vector2i=d.face;var end:=Terminal.point(d.end_cell);var f:=Vector2(face);var side:=f.orthogonal()
	var probes:=cap_samples(lay,d);var protected:Array=[]
	for pad:int in lay.pad_to_cell:
		var pos:=Terminal.point(Vector2i(pad%15,floori(pad/15.0)))
		if pos.distance_to(end)<195.:protected.append(pos)
	var treasures:Array=[]
	for k:int in preload("res://scripts/garden_guard/m13/generated/core/m45_treasure_footprint.gd").treasure_cells(lay):
		var c:=Terminal.point(Vector2i(k%15,floori(k/15.0)))
		if c.distance_to(end)>190.:continue
		# Painted treasure/chest/health strip and its upper-right gold leaf.
		for x:float in [-21.,-12.,0.,12.,21.]:
			for y:float in [-13.,0.,14.,22.]:treasures.append(c+Vector2(x,y))
		treasures.append(c+Vector2(24,-28));treasures.append(c+Vector2(15,-21))
	var shifts:Array=[0.,-3.,3.,-6.,6.]
	if lay.get("home_spur",false):shifts=[0.,-1.5,1.5,-3.,3.,-4.5,4.5,-6.,6.,-7.5,7.5,-9.,9.,-10.5,10.5]
	if probes.size()==9:shifts.append_array([-12.,12.,-18.,18.,-24.,24.])
	var winning:Dictionary={};var best:=INF
	var bay:bool=lay.get("home_spur",false)
	var h_for_skin:=roundi(106.*float(spec.visible_bbox_px_xyxy[3]-spec.visible_bbox_px_xyxy[1])/float(spec.visible_bbox_px_xyxy[2]-spec.visible_bbox_px_xyxy[0]))
	h_for_skin=clampi(h_for_skin,90,113)
	var sizes:Array=[Vector2i(124,h_for_skin+9),Vector2i(116,h_for_skin+5),Vector2i(108,h_for_skin)]
	var avoid:Array=[]
	if bay:
		for path:Array in lay.paths:
			for p:Array in preload("res://scripts/garden_guard/s5_routes.gd").expand(path):
				var pos:=Terminal.point(Vector2i(p[0],p[1]))
				if pos!=end and pos.distance_to(end)<145. and pos not in avoid:avoid.append(pos)
		if face.y!=0:sizes.append_array([Vector2i(112,78),Vector2i(106,73),Vector2i(100,67)])
		else:sizes.append_array([Vector2i(86,83),Vector2i(78,78),Vector2i(72,74)])
	var depths:Array=[9.,12.,16.,20.,24.,30.,36.]
	if bay:depths=[8.,9.,10.,11.,12.,13.,14.,15.,16.,17.,18.,19.,20.,22.,24.,28.]
	for size:Vector2i in sizes:
		var v:=image_for(tex,spec,face,size,bay)
		if v.is_empty():continue
		for depth:float in depths:
			for sideways:float in shifts:
				var start:Vector2=end+f*depth+side*sideways-v.center
				start=start.clamp(OUT.position,OUT.end-v.size)
				var mouth:Vector2=start+v.center
				var over:float=(mouth-end).dot(f);var misalign:=absf((mouth-end).dot(side))
				var blocked:=0;var fringe:=0
				for pad:Vector2 in protected:
					if solid(v,start,pad):blocked+=1
					for dx:Vector2 in [Vector2(4,0),Vector2(-4,0),Vector2(0,4),Vector2(0,-4)]:
						if solid(v,start,pad+dx):fringe+=1
				var props_touch:=0
				for pt:Vector2 in treasures:props_touch+=int(solid(v,start,pt))
				var uncovered:=0
				for p:Vector2 in probes:uncovered+=int(not solid(v,start,p))
				# A side bay lies across a continuous ribbon. Do not push its sill
				# past the actual bank just to clear a nearby prop.
				var off_bank:float=maxf(0.,over-15.) if probes.size()==9 else 0.
				var cost:=off_bank*6500.+blocked*50000.+fringe*1100.+uncovered*500.+props_touch*280.+maxf(0.,8.-over)*120.+misalign*5.+absf(over-16.)*.7+(124.-size.x)*.29
				if bay:
					for pos:Vector2 in avoid:
						if solid(v,start,pos):cost+=55000.
					# Keep a visible neck between the main ribbon bank and the sill.
					cost+=maxf(0.,over-17.)*40.+uncovered*6000.+props_touch*1800.
					if face==Vector2i.DOWN:
						var neck:float=Terminal.point(lay.home_junction).y-WIDTH*.5-(start.y+v.size.y)
						cost+=maxf(0.,12.-neck)*450.
				if cost>=best:continue
				best=cost
				var r:=Rect2(start,v.size)
				winning={"body":r,"draw_rect":r,"visible_rect":r,"tex":v.tex,"foot":Vector2(r.get_center().x,r.end.y-r.size.y*.12),
					"door":mouth,"entry":mouth,"threshold_a":start+Vector2(v.mouth[0]),"threshold_b":start+Vector2(v.mouth[1]),
					"source_throat":v.source_throat,"road_width":WIDTH,"door_clear_width":absf((Vector2(v.mouth[1])-Vector2(v.mouth[0])).dot(side)),
					"press_px":over,"side_offset_px":misalign,"cap_samples":probes.size(),"cap_visible":uncovered,
					"treasure_conflicts":props_touch,"covered_feet":blocked,"covered_foot_fringe":fringe,"mirrored":face==Vector2i.RIGHT,"id":id}
	if bay and face==Vector2i.DOWN:
		winning.exposed_bay_px=Terminal.point(lay.home_junction).y-WIDTH*.5-Rect2(winning.body).end.y
	winning.merge(d)
	return winning
