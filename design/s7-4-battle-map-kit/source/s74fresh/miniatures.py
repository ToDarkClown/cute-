import bpy,math,random,sys,os
from mathutils import Vector
from pathlib import Path
P=Path(__file__).resolve().parent
mode=sys.argv[-1] if "--" in sys.argv else "forest"
r=random.Random(785 if mode=="forest" else 590)
def h(s):
 s=s.strip('#');a=[int(s[i:i+2],16)/255 for i in (0,2,4)]
 return tuple(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in a)+(1,)
def mat(n,color,noise=None,rough=.68,glow=0,bump=.1,scale=12):
 m=bpy.data.materials.new(n);m.use_nodes=True
 nd=m.node_tree.nodes;ln=m.node_tree.links;bs=nd.get("Principled BSDF")
 bs.inputs["Base Color"].default_value=h(color);bs.inputs["Roughness"].default_value=rough
 if noise:
  tex=nd.new("ShaderNodeTexNoise");tex.inputs["Scale"].default_value=scale;tex.inputs["Detail"].default_value=3.0;tex.inputs["Roughness"].default_value=.72
  uv=nd.new("ShaderNodeTexCoord");ln.new(uv.outputs["Object"],tex.inputs["Vector"])
  ram=nd.new("ShaderNodeValToRGB");ram.color_ramp.elements[0].position=.23;ram.color_ramp.elements[0].color=h(color);ram.color_ramp.elements[1].position=.79;ram.color_ramp.elements[1].color=h(noise)
  ln.new(tex.outputs["Fac"],ram.inputs[0]);ln.new(ram.outputs[0],bs.inputs["Base Color"])
  if bump:
   b=nd.new("ShaderNodeBump");b.inputs["Strength"].default_value=bump;b.inputs["Distance"].default_value=.035
   ln.new(tex.outputs["Fac"],b.inputs["Height"]);ln.new(b.outputs[0],bs.inputs["Normal"])
 if glow:
  bs.inputs["Emission Color"].default_value=h(color);bs.inputs["Emission Strength"].default_value=glow
 return m
def rgb(s):return h(s)[:3]
def model(o,n,m):
 o.name=n
 if m:o.data.materials.append(m)
 return o
def mesh(n,vs,faces,m):
 data=bpy.data.meshes.new(n);data.from_pydata(vs,[],faces);data.update()
 o=bpy.data.objects.new(n,data);bpy.context.collection.objects.link(o);return model(o,n,m)
def bevel(o,w,s=3):
 b=o.modifiers.new("Soft hand-cut edge","BEVEL");b.width=w;b.segments=s;b.affect='EDGES'
 b=o.modifiers.new("Area weighted normals","WEIGHTED_NORMAL");b.keep_sharp=True
 return o
def smooth(o):
 for p in o.data.polygons:p.use_smooth=True
 return o
def box(n,xy,z,dim,m,b=.05,angle=0):
 bpy.ops.mesh.primitive_cube_add(size=2,location=(xy[0],xy[1],z))
 o=bpy.context.object;o.dimensions=dim
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 if b:bevel(o,b)
 o.rotation_euler.z=angle
 return model(o,n,m)
cache={}
def orb(n,x,y,z,s,m,angle=0):
 if m.name in cache:
  o=bpy.data.objects.new(n,cache[m.name]);bpy.context.collection.objects.link(o);o.location=(x,y,z)
 else:
  bpy.ops.mesh.primitive_uv_sphere_add(segments=18,ring_count=12,radius=1,location=(x,y,z))
  o=smooth(bpy.context.object);model(o,n,m);cache[m.name]=o.data
 o.scale=s;o.rotation_euler.z=angle;return o
def tube(n,pts,m,rad=.03,closed=False):
 d=bpy.data.curves.new(n,"CURVE");d.dimensions='3D';d.resolution_u=12;d.bevel_depth=rad;d.bevel_resolution=2
 g=d.splines.new('POLY');g.points.add(len(pts)-1)
 for p,q in zip(g.points,pts):p.co=(*q,1)
 g.use_cyclic_u=closed
 o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o)
 if m:d.materials.append(m)
 return o
def cy(n,x,y,z,r1,r2,height,m,vert=18,soft=.035):
 bpy.ops.mesh.primitive_cone_add(vertices=vert,radius1=r1,radius2=r2,depth=height,location=(x,y,z))
 o=model(bpy.context.object,n,m)
 if soft:bevel(o,soft,2)
 return o
def pole(n,a,b,m,rad=.036):
 a,b=Vector(a),Vector(b);v=b-a;mid=(a+b)*.5
 o=cy(n,*mid,rad,rad*.81,v.length,m,9,.006);o.rotation_euler=v.to_track_quat("Z","Y").to_euler();return o
def donut(n,x,y,z,rx,ry,m,rad=.022,rot=0,part=1,phase=0):
 pts=[]
 for i in range(39):
  a=phase+math.tau*i/38*part;u=rx*math.cos(a);v=ry*math.sin(a);pts.append((x+u*math.cos(rot)-v*math.sin(rot),y+u*math.sin(rot)+v*math.cos(rot),z))
 return tube(n,pts,m,rad,False)
def contour(cx,cy,a,b,j=0):
 pts=[]
 for i in range(80):
  t=math.tau*i/80;rad=1+.08*math.sin(3*t+j)+.047*math.cos(5*t+.7*j)+.025*math.sin(8*t+j)
  pts.append((cx+a*math.cos(t)*rad,cy+b*math.sin(t)*rad))
 return pts
def slab(n,points,z,dep,m,edge=None,soft=.13):
 l=len(points);vs=[(x,y,z-dep) for x,y in points]+[(x,y,z) for x,y in points]
 faces=[tuple(reversed(range(l))),tuple(range(l,l*2))]+[(j,(j+1)%l,(j+1)%l+l,j+l) for j in range(l)]
 o=mesh(n,vs,faces,m)
 if edge:
  o.data.materials.append(edge)
  for q in list(o.data.polygons)[2:]:q.material_index=1
 if soft:bevel(o,soft,4)
 return o
def cat(points,n=17):
 ps=[Vector((x,y,0)) for x,y in points];o=[]
 for i in range(len(ps)-1):
  a,b,c,d=ps[max(0,i-1)],ps[i],ps[i+1],ps[min(len(ps)-1,i+2)]
  for j in range(n):
   t=j/n;q=.5*(2*b+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3);o.append(q)
 return o+[ps[-1]]
def arcpts(ps,step):
 seg=0;arr=[ps[0]];travel=0
 for a,b in zip(ps,ps[1:]):
  d=(b-a).length
  while travel+d>=step:
   t=(step-travel)/d
   if t<0 or t>1:break
   q=a.lerp(b,t);arr.append(q);a=q;d=(b-a).length;travel=0
  travel+=d
 return arr
def lane(n,ps,z,w,m):
 ps=cat(ps,22);l=len(ps);vs=[]
 for k,q in enumerate(ps):
  d=(ps[min(l-1,k+1)]-ps[max(0,k-1)]).normalized(); v=Vector((-d.y,d.x,0))*(w*(1+.11*math.sin(k*.15))*.5);vs += [(q.x+v.x,q.y+v.y,z),(q.x-v.x,q.y-v.y,z)]
 o=mesh(n,vs,[(a*2+1,(a+1)*2+1,(a+1)*2,a*2) for a in range(l-1)],m)
 solid=o.modifiers.new('Hand-rounded slab thickness','SOLIDIFY');solid.thickness=.046;bevel(o,.039,3)
 return ps
def pointlight(n,pos,color,power,radius):
 d=bpy.data.lights.new(n,type="POINT");d.color=rgb(color);d.energy=power;d.shadow_soft_size=radius
 o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o);o.location=pos
 return o
def area(n,pos,aim,size,power,color):
 d=bpy.data.lights.new(n,type='AREA');d.energy=power;d.shape='DISK';d.size=size;d.color=rgb(color)
 o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o);o.location=pos;o.rotation_euler=(Vector(aim)-o.location).to_track_quat('-Z','Y').to_euler()
def start():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.cycles.samples=42;sc.cycles.use_denoising=False;sc.cycles.adaptive_threshold=.042;sc.cycles.max_bounces=6;sc.cycles.diffuse_bounces=3;sc.cycles.glossy_bounces=3
 sc.render.threads_mode='FIXED';sc.render.threads=8
 sc.render.resolution_x=1380;sc.render.resolution_y=1000;sc.render.resolution_percentage=100
 sc.world.use_nodes=True;w=sc.world.node_tree.nodes.get('Background')
 w.inputs['Color'].default_value=h("8098b9" if mode=="forest" else "a4a8c5");w.inputs['Strength'].default_value=.52 if mode=="forest" else .72
 bpy.ops.object.camera_add(location=(3.45,-12.4,17.1))
 o=bpy.context.object;o.rotation_euler=(Vector((0,.2,.08))-o.location).to_track_quat('-Z','Y').to_euler();o.data.type='ORTHO';o.data.ortho_scale=16.55 if mode=="forest" else 16.60;sc.camera=o
 sc.view_settings.view_transform='AgX'
 try:sc.view_settings.look='AgX - Medium High Contrast'
 except:pass
 return sc
sc=start(); snow=mode!="forest"
wood=[mat('Warm wood '+str(i),a,b,.69,scale=17) for i,(a,b) in enumerate([('9b624f','bc8c63'),('9b6750','c59a72'),('ae7856','d0a27b'),('895d4b','bb8869'),('b68762','d4ac81')])]
lightwood=mat('Cream rails','be9670','e0ba89',.66,scale=13)
dark=mat('Walnut joints','51413f','775a4b',.65,scale=15)
rose=mat('Soft apricot roof','945661','ca8277',.59,scale=20)
scarlet=mat('Soft terracotta','a6655b','d49475',.72,scale=18)
ivory=mat('Warm plaster','d9b78f','f1d0a5',.77,scale=20)
gold=mat('Burnished copper','ab794e','d29155',.38,scale=20)
lace=mat('Rope','d6b085','fae0ae',.80,scale=25)
window=mat('Amber paper lantern','eea652',rough=.34,glow=2.2)
window2=mat('Windows | candle light','f6bc6e',rough=.36,glow=1.55)
leaf=[mat('Foliage '+str(i),a,b,.78,bump=.18,scale=15) for i,(a,b) in enumerate([('406653','6d9370'),('658356','a5a566'),('5b826b','95a674'),('3e6861','7b9980'),('6a8f64','b4b577')])]
petal=mat('Pond petals','c68983','f4c1a3',.67,scale=18)
stone=[mat('Rounded rock '+str(i),a,b,.81,bump=.13,scale=14) for i,(a,b) in enumerate(([('698384','a0afaa'),('7f8292','b0b3bf'),('767686','aaa5b0')] if snow else [('4d6460','84937b'),('546b67','899a91'),('697363','9b9d87')]))]
pond=mat('Water painted cerulean', '23717b' if snow else '174c58','66adac' if snow else '3d8880',.23,scale=1.4,bump=.105)
waterlight=mat('Muted water glint','78b3b0' if snow else '789991',rough=.50,glow=.045)
ground1=mat('Landscape color','6a8b81' if snow else '355e4e','7c9292' if snow else '668761',.91,scale=1.9,bump=.11)
ground2=mat('Moss dry island','7c9381' if snow else '436a4f','95aa88' if snow else '829565',.84,scale=3.2,bump=.14)
soil=mat('Padded cut earth','7d6d75' if snow else '514f49','ad8a80' if snow else '746c56',.88,scale=4,bump=.17)
white=mat('Cozy snow','c4d5e7','f0ebe8',.88,scale=2.6,bump=.11)
drift=mat('Snow rose bounce','bccbdf','ead9de',.82,scale=4.8)
whitebeam=mat('Snow highlights','e0e6ee','fff4df',.8,scale=15)
pale=mat('Foot-travel stone','a3959c' if snow else 'b3946b','cbb1a0' if snow else 'cca879',.83,scale=7,bump=.15)
lakeedge=mat('Shallower shore','66aeb2' if snow else '426e63','81beb7' if snow else '7fa183',.63,scale=4)
def flowers(x,y,z,s,count=3):
 for i in range(count):
  px=x+r.uniform(-.17,.17)*s;py=y+r.uniform(-.15,.15)*s;hh=r.uniform(.065,.19)*s
  pole('Wildleaf stems',(x,y,z),(px,py,z+hh),leaf[2],.014*s)
  for j in range(4):
   a=math.tau*j/4;orb('Tiny petals',px+math.cos(a)*.045*s,py+math.sin(a)*.045*s,z+hh,(.041*s,.032*s,.018*s),petal,a)
  orb('Pollen dot',px,py,z+hh+.01,(.035*s,.034*s,.023*s),gold)
def grasses(x,y,z,sz):
 for i in range(r.randint(4,7)):
  px=x+r.uniform(-.12,.12)*sz;py=y+r.uniform(-.12,.12)*sz
  d=r.uniform(.13,.25)*sz
  o=orb('Moss bud',px,py,z+d*.34,(.047*sz,.03*sz,d),r.choice(leaf),r.random()*3);o.rotation_euler.x=r.uniform(-.4,.4)
def rock(x,y,z,sz,snow=False):
 o=orb('Soft boulder',x,y,z+sz*.20,(sz*.48,sz*.37,sz*.31),r.choice(stone),r.random()*2.8)
 if snow:orb('Soft snow cap',x-sz*.027,y+.04*sz,z+sz*.37,(sz*.408,sz*.34,sz*.18),r.choice([white,whitebeam,drift]),r.random()*.5)
 return o
def tree(x,y,z,s,kind):
 o=cy('Tapered trunk',x,y,z+.55*s,.120*s,.065*s,1.1*s,wood[2],16,.035*s)
 if kind=='willow':
  for dx,dy,hg,k in [(-.35,.06,1.15,3),(.22,.06,1.46,2),(.10,-.36,1.21,0),(.39,.24,1.29,4),(-.39,.34,1.13,1)]:
   pole('Willow spread',(x,y,z+.57*s),(x+dx*s,y+dy*s,z+hg*s),wood[1],.057*s)
   for j in range(2):
    cx=x+(dx+r.uniform(-.17,.17))*s;cyy=y+(dy+r.uniform(-.16,.16))*s;zz=z+s*(hg+r.uniform(.08,.23))
    orb('Rounded foliage',cx,cyy,zz,(s*r.uniform(.34,.49),s*r.uniform(.33,.48),s*r.uniform(.32,.40)),leaf[(k+j)%5],r.random()*2)
 elif kind=='plum':
  for dx,dy,hh in [(-.38,.05,1.32),(.34,.20,1.29),(-.12,.32,1.54),(.28,-.13,1.42)]:
   pole('Snow plum branch',(x,y,z+.70*s),(x+dx*s,y+dy*s,z+hh*s),wood[1],.045*s)
   for i in range(4):
    px=x+s*(dx+r.uniform(-.16,.16));py=y+s*(dy+r.uniform(-.16,.16));pz=z+s*(hh+r.uniform(-.14,.14))
    orb('Frozen red berry',px,py,pz,(.064*s,.050*s,.054*s),rose)
    if i%2:orb('Frost cap',px-.018*s,py,pz+.042*s,(.063*s,.045*s,.022*s),whitebeam)
def lantern(x,y,z,scale=1,light=False):
 orb('Honey acorn golden glass',x,y,z,(.135*scale,.135*scale,.166*scale),window)
 orb('Acorn scallop cap',x,y,z+.116*scale,(.167*scale,.161*scale,.087*scale),wood[0])
 cy('Stem',x,y,z+.210*scale,.022*scale,.016*scale,.062*scale,gold,8,.007)
 for j in range(8):
  a=j*math.tau/8;orb('Cap scallop',x+.12*scale*math.cos(a),y+.12*scale*math.sin(a),z+.137*scale,(.036*scale,.039*scale,.032*scale),wood[j%len(wood)])
 if light:pointlight('Local acorn light',(x,y,z-.045*scale),'ffb469',21*scale,.38)
def paw_tiles(x,y,z,sz): 
 for i in range(4):
  a=.28+i*.65
  orb('Tiny stepping pebble',x+i*.169*sz,y+math.sin(a)*sz*.26,z,(.078*sz,.062*sz,.019*sz),r.choice(stone),a)
def lily(x,y,z,s):
 rx=s*.19;ry=s*.145
 pts=[(x+rx*math.cos(a),y+ry*math.sin(a)) for a in [i*math.tau/32 for i in range(3,32)]]
 pts.append((x+rx*.18,y+ry*.09))
 slab('Folded lily',pts,z,.034*s,r.choice(leaf),None,.02*s)
 tube('Leaf vein',[(x-rx*.82,y-.02,z+.008),(x-rx*.4,y+.006,z+.009),(x+.02,y+.02,z+.010),(x+rx*.138,y+.023,z+.014)],leaf[4],.011*s)
 if r.random()<.39:
  for i in range(6):
   t=i*math.tau/6
   a=orb('Lotus petal',x+.062*s*math.cos(t),y+.062*s*math.sin(t),z+.09*s,(.069*s,.040*s,.055*s),petal,t)
  orb('Lotus center',x,y,z+.105*s,(.049*s,.043*s,.039*s),gold)
def archwindow(x,y,z,w,h0,glow,snow=False):
 # the north-facing wall's exterior is towards -Y.
 frame=mat('Case frame '+str(round(x,2)),'987057','c19772',.66,scale=15)
 for w0,h1,dy,m in [(w*1.18,h0*1.10,0,frame),(w,h0,-.023,glow)]:
  xx=[-w0/2,w0/2]; base=z
  pts=[(-w0/2,base),(w0/2,base),(w0/2,base+h1*.52)]
  for i in range(1,12):
   a=i*math.pi/11;pts.append((w0*.5*math.cos(a),base+h1*.52+math.sin(a)*h1*.48))
  mesh("Rounded luminous inset",[(x+a,y+dy,b) for a,b in pts],[tuple(reversed(range(len(pts))))],m)
 pole('Window stile',(x,y-.034,z),(x,y-.034,z+h0*.93),dark,.018)
 pole('Window rail',(x-w*.48,y-.034,z+h0*.44),(x+w*.48,y-.034,z+h0*.44),dark,.018)
def cottage(x,y,z,s,style):
 cold=style=='bath';lodge=style=='workshop'
 width=(2.50 if cold else 1.71 if lodge else 1.33)*s;dep=(1.34 if cold else 1.07)*s;hw=width*.5;d=dep*.5; wall=(.92 if cold else .82)*s
 # plinth and side cladding
 box('Footed cottage base',(x,y),z+.11*s,(width+(.18*s),dep+.17*s,.25*s),stone[1],.073*s)
 box('Rounded limewashed cottage',(x,y),z+.17*s+wall*.5,(width,dep,wall),ivory,.091*s)
 for i in range(4):
  box('Tongue-and-groove lower wall',(x,y-d-.006),z+(.25+i*.112)*s,(width-.105*s,.04*s,.09*s),wood[i],.016*s)
 for px in [-hw+.07*s,hw-.07*s]:
  box('Joinery corner strip',(x+px,y-d-.02),z+wall*.53,(.086*s,.08*s,wall*.81),dark,.018*s)
 for i in range(5):
  box('Side wall boards',(x+hw+.001,y),z+(.25+i*.119)*s,(.04*s,dep-.10*s,.097*s),wood[i],.015*s)
 box('Threshold stone',(x,y-d-.13*s),z+.08*s,(.53*s,.26*s,.14*s),stone[0],.05*s)
 for ox in ([-.74,0,.74] if cold else [-.41,.34] if lodge else [0]):
  archwindow(x+ox*s,y-d-.041*s,z+.34*s,.37*s,.46*s,window2)
 # Curved hipped ridge joined to overlapping individual rounded slats. Different materials per region.
 rise=(.69 if cold else .63)*s;over=.15*s
 rwidth=width/2+over;rdep=dep/2+.22*s;rh=z+wall+.12*s
 vs=[];l=12
 for i in range(l+1):
  t=i/l;u=-rdep+t*2*rdep;roofz=rh+rise*max(0,1-(abs(u)/rdep)**1.17)
  xs=rwidth-(.085*s)*(1-abs(u)/rdep);vs.extend([(x-xs,y+u,roofz),(x+xs,y+u,roofz)])
 o=mesh('Curved plaster roof surface',vs,[tuple([k*2,k*2+1,k*2+3,k*2+2]) for k in range(l)],rose if cold else leaf[0]);so=o.modifiers.new('Roof overhang thickness','SOLIDIFY');so.thickness=.072*s;bevel(o,.028*s,3)
 for end in [-1,1]:
  side=[]
  for i in range(13):
   u=-rdep+i*2*rdep/12;zz=rh+rise*max(0,1-(abs(u)/rdep)**1.17)
   side.append((x+end*(rwidth-(.085*s)*(1-abs(u)/rdep)),y+u,zz+.025*s))
  tube('Bowed front bargeboard',side,wood[1],.048*s)
  mesh('Curved gable',[(x+end*(hw-.008),y-rdep,rh-.07*s)]+[(x+end*(hw-.008),u,v-.045*s) for _,u,v in side]+[(x+end*(hw-.008),y+rdep,rh-.07*s)],[tuple(range(len(side)+2))],wood[1])
 if cold:
  for j in range(5):
   ry=(j-2)*rdep*.34; zz=rh+rise*(1-(abs(ry)/rdep)**1.17)
   orb('Uneven cotton snow along roof',x-.055*s,y+ry,zz+.026*s,(rwidth*r.uniform(.84,1.03),rdep*.27,.113*s),whitebeam)
  box('Terracotta flue',(x+hw*.56,y+.21*s),rh+rise*.93,(.22*s,.25*s,.54*s),scarlet,.07*s)
  box('Flue cap',(x+hw*.56,y+.21*s),rh+rise*1.32,(.32*s,.34*s,.12*s),rose,.03*s)
 else:
  for k in range(7):
   for j in range(4 if lodge else 3):
    ry=(-.78+k*.25)*rdep;u=-rwidth+(j+0.5)*2*rwidth/(4 if lodge else 3)+.04*s*(k%2)
    zz=rh+rise*(1-(abs(ry)/rdep)**1.17)
    o=orb('Hand-carved roof leaf shingle',x+u,y+ry,zz+.016*s,(rwidth/(3.2 if lodge else 2.55),.19*s,.041*s),leaf[(k+j)%5])
    o.rotation_euler.x=(ry<0 and 0.55 or -.55)
  tube('Gutter trim',( (x-rwidth,y-rdep,rh),(x+rwidth,y-rdep,rh) ),wood[1],.047*s)
  if lodge:
   # Low drying rack and lit acorn at eave; leave passage free.
   for px in [-.77,.77]:
    box('Overhang column',(x+px*s,y-d-.19*s),z+.44*s,(.085*s,.085*s,.83*s),wood[0],.022*s)
   lantern(x+hw*.59,y-d-.20*s,z+.74*s,.85*s,True)
 if s>.87:pointlight('Workshop window bounce',(x,y-d-.12*s,z+.59*s),'ffc486',26*s,.36)
def bridge(points,z,width):
 ps=arcpts(cat(points,21),.213)
 for k,q in enumerate(ps):
  d=(ps[min(len(ps)-1,k+1)]-ps[max(0,k-1)]).normalized();a=math.atan2(d.y,d.x)
  hh=z+math.sin(k/(len(ps)-1)*math.pi)*.13
  box('Amber plank trestle',(q.x,q.y),hh,(.225,width+r.uniform(-.025,.105),.118),r.choice(wood),.028,a)
  for u in [-.36*width,.36*width]:
   v=Vector((-d.y,d.x,0))*u
   if k%2==0:orb('Dark pegged planks',q.x+v.x,q.y+v.y,hh+.061,(.021,.021,.009),dark)
  if k%6==1:
   for u in [-.43*width,.43*width]:
    v=Vector((-d.y,d.x,0))*u
    pole('Trestle foot',(q.x+v.x,q.y+v.y,.04),(q.x+v.x,q.y+v.y,hh),dark,.067)
 for sign in [-1,1]:
  bet=[]
  for k in range(2,len(ps)-2,5):
   q=ps[k];d=(ps[k+1]-ps[k-1]).normalized();v=Vector((-d.y,d.x,0))*(.48*width*sign); x,y=q.x+v.x,q.y+v.y
   hh=z+math.sin(k/(len(ps)-1)*math.pi)*.13
   cy('Short rail post',x,y,hh+.201,.062,.054,.37,lightwood,12,.031)
   orb('Pegs soft cap',x,y,hh+.408,(.058,.057,.057),lightwood)
   bet.append(Vector((x,y,hh+.306)))
  for a,b in zip(bet,bet[1:]):
   tube('Soft bowed rail',[tuple(a.lerp(b,j/8)+Vector((0,0,-.081*math.sin(j*math.pi/8)))) for j in range(9)],lace,.023)
 return ps
def tub(x,y,z,s):
 cy('Steamed cedar soaking barrel',x,y,z+.29*s,.51*s,.60*s,.54*s,wood[2],26,.052*s)
 for j in range(25):
  a=j*math.tau/25;pole('Individually scored cedar stave',(x+math.cos(a)*.516*s,y+math.sin(a)*.515*s,z+.064*s),(x+math.cos(a)*.595*s,y+math.sin(a)*.593*s,z+.542*s),wood[(j+1)%5],.021*s)
 for hh,rad in [(.19,.54),(.41,.575)]:
  donut('Dark timber hoops',x,y,z+hh*s,rad*s,rad*s,dark,.024*s)
 cy('Steamy water surface',x,y,z+.559*s,.528*s,.517*s,.018*s,pond,45,.018*s)
 donut('Barrel rounded rim',x,y,z+.547*s,.553*s,.552*s,lightwood,.054*s)
 donut('Water open ripple',x+.12*s,y-.06*s,z+.574*s,.18*s,.14*s,waterlight,.012*s,part=.74)
 box('Tub little step',(x+.18*s,y-.63*s),z+.095*s,(.43*s,.28*s,.17*s),wood[1],.031*s)
def ditch_reeds(x,y,z,s):
 for j in range(r.randint(5,9)):
  dx=r.uniform(-.20,.22)*s;dy=r.uniform(-.20,.22)*s;hg=r.uniform(.20,.53)*s
  pole('Water bank reed',(x,y,z),(x+dx,y+dy,z+hg),leaf[j%5],.012*s)
  if j%3==0:orb('Cattail tip',x+dx,y+dy,z+hg,(.032*s,.032*s,.081*s),wood[3])
def flags(x,y,z,s):
 a=(x-.66*s,y,z+1.09*s);b=(x+.66*s,y+.08*s,z+1.12*s)
 for px,py,pz in [a,b]:
  pole('Laundry pole',(px,py,z),(px,py,pz),wood[2],.035*s)
  orb('Wooden finial',px,py,pz,(.048*s,.048*s,.054*s),gold)
 pts=[]
 for i in range(11):
  t=i/10;pts.append((a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t-.14*s*math.sin(math.pi*t)))
 tube('Curved cotton rope',pts,lace,.014*s)
 for k,(p,q) in enumerate([(1,3),(4,6),(7,9)]):
  u,v=pts[p],pts[q];hh=(.20+(.095 if k%2 else 0))*s
  m=mesh('Handwoven towels',[u,v,(v[0]-.02*s,v[1]-.038*s,v[2]-hh),(u[0]+.018*s,u[1]-.09*s,u[2]-hh*.90)],[(0,1,2,3)],[scarlet,ivory,rose][k])
  m.modifiers.new('Cloth thickness','SOLIDIFY').thickness=.014*s
  tube('Towel woven hem',[(u[0]+.02*s,u[1]-.09*s,u[2]-hh*.89),(v[0]-.02*s,v[1]-.038*s,v[2]-hh)],ivory,.013*s)
def terrace(x,y,z,a,b,phase,kind):
 pts=contour(x,y,a,b,phase)
 if kind=="winter":
  slab('Snow village terrace',pts,z-.025,.49,soil,soil,.13)
  slab('Snow sheet with soft overhang',contour(x-.015,y+.025,a*1.012,b*1.008,phase),z+.02,.13,white,whitebeam,.066)
  for q in pts[::9]:
   if q[1]<y+.22:
    o=orb('Overhanging scallop drift',q[0],q[1],z-.04,(.24,.17,.14),r.choice([white,drift]))
  return z+.02
 slab('Vegetated pond island',pts,z,.42,ground2,soil,.116)
 return z
def steam(x,y,z,s):
 vs=mat('Matte faint ivory steam '+str(x),'ecede4',rough=1)
 nd=vs.node_tree.nodes;ln=vs.node_tree.links
 for q in list(nd):nd.remove(q)
 output=nd.new('ShaderNodeOutputMaterial');v=nd.new('ShaderNodeVolumePrincipled');v.inputs['Color'].default_value=h('e2e9e9');v.inputs['Anisotropy'].default_value=.11
 noise=nd.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=3.7;noise.inputs['Detail'].default_value=2
 tx=nd.new('ShaderNodeTexCoord');ln.new(tx.outputs['Generated'],noise.inputs['Vector'])
 sph=nd.new('ShaderNodeVectorMath');sph.operation='DISTANCE';sph.inputs[1].default_value=(.5,.5,.5);ln.new(tx.outputs['Generated'],sph.inputs[0])
 ramp=nd.new('ShaderNodeMapRange');ramp.inputs['From Min'].default_value=.08;ramp.inputs['From Max'].default_value=.47;ramp.inputs['To Min'].default_value=1.65;ramp.inputs['To Max'].default_value=0
 ln.new(sph.outputs['Value'],ramp.inputs[0]);mix=nd.new('ShaderNodeMath');mix.operation='MULTIPLY';ln.new(ramp.outputs[0],mix.inputs[0]);ln.new(noise.outputs["Fac"],mix.inputs[1]);ln.new(mix.outputs[0],v.inputs['Density']);ln.new(v.outputs[0],output.inputs['Volume'])
 orb('Little plume of steam',x,y,z,(.42*s,.32*s,.61*s),vs)
def pond_forest():
 area('Filtered late sun',(-4,-5,8),(0,0,0),7,1500,"f9cfaa")
 area('Soft cyan sky',(-4,4,6),(-1,1,0),8,1580,"adcec4")
 area('Rim sky',(5,4,7),(0,-1,0),6.5,1720,"cae1bc")
 under=mat('Deep board backing','30544c','527965',.9,scale=1.1)
 box('Surrounding moss sheet',(0,0),-.67,(200,200,.15),under,.02)
 slab('Pond landform',contour(-.1,.15,8.05,5.1,1.1),.08,.64,ground1,soil,.18)
 slab('Inner pond banks',contour(-.53,-.04,5.82,3.55,1.7),.17,.22,lakeedge,soil,.15)
 slab('Deep forest lagoon',contour(-.53,-.02,5.50,3.27,1.7),.20,.13,pond,None,.065)
 pond_bounds=(-.53,-.02,5.15,2.92)
 terrace(-5.64,-.45,.43,2.02,2.23,1.1,'forest')
 terrace(4.88,.54,.43,2.93,2.74,1.45,'forest')
 terrace(-.18,3.1,.40,4.72,1.76,.60,'forest')
 terrace(.30,-3.33,.39,4.86,1.63,2.89,'forest')
 # crescent bridge actually built from many independent wooden planks
 path=[(-7.65,-1.11),(-5.55,-.85),(-4,-.80),(-2.65,-.55),(-1.66,.03),(-.85,.69),(.07,.96),(.98,.78),(2.02,.19),(2.77,-.40),(3.62,-.56),(4.72,-.26),(6.65,.94)]
 ps=bridge(path,.515,1.14)
 for xx,yy,s in [(-3.75,1.82,.91),(-2.50,2.98,.94),(3.85,1.25,1.08),(5.82,.91,.78)]:
  cottage(xx,yy,.42,s,'workshop' if xx>2 and xx<5 else 'hut')
 for xx,yy,s,zh in [(-6.7,1.52,1.13,.42),(-6.98,2.28,1.22,.42),(-5.36,2.37,.91,.42),(-3.85,3.80,1.17,.40),(-2.16,4.23,1.12,.40),(-.82,3.95,1.16,.4),(.62,3.92,1.03,.4),(1.85,3.66,.81,.4),(4.26,3.29,.96,.43),(6.27,2.45,1.14,.44),(6.55,3.12,.81,.44)]:
  tree(xx,yy,zh,s,'willow')
 for xx,yy,ss in [(-6.65,-2.80,.93),(-4.44,-3.16,1.05),(-2.96,-3.71,.82),(5.73,-2.11,1.19),(6.67,-1.64,.85),(4.33,-3.51,.95)]:
  tree(xx,yy,.42,ss,'willow')
 for x,y,z,s in [(-5.28,-1.7,.44,1.12),(-5,1.75,.44,.74),(-.10,1.58,.37,.68),(2.70,1.06,.47,.82),(4.03,-1.41,.45,.8),(5.47,-.33,.44,1.04),(1.85,-3.30,.43,.64),(-3.10,-2.76,.42,.70)]:
  tube('Bent nursery hook',[(x,y,z),(x+.025,y,z+.54*s),(x+.18*s,y,z+.93*s),(x+.40*s,y,z+1.01*s),(x+.59*s,y,z+.85*s)],wood[1],.043*s)
  lantern(x+.59*s,y,z+.62*s,s,True)
 for x,y,z,s in [(-5.98,-1.7,.44,1),(-4.78,-1.42,.44,.85),(-4.33,-2.52,.4,.98),(-4,1.24,.4,.56),(-3.32,2.37,.4,.54),(-1.3,2.21,.40-0.01,.9),(1.09,2.38,.39,.9),(3.51,-1.29,.43,.76),(4,-.9,.43,.57),(4.72,2.30,.43,.72),(6.05,-.19,.43,.91),(3.62,-3.02,.38,.82),(.92,-3,.39,.92),(-.87,-3.04,.40,.76),(-2.77,-3.92,.40,.87)]:
  flowers(x,y,z,s,3);grass_x=x+.29;grasses(grass_x,y-.10,z,s)
 for x,y,s in [(-5.02,-1.5,.67),(-4.42,-1.82,.80),(-3.93,-2.0,.68),(-2.3,-2.8,.70),(-1.76,-2.89,.52),(-.76,-2.85,.74),(.31,-3.09,.62),(1.29,-2.89,.77),(2.61,-2.61,.85),(2.89,-2.45,.47),(3.05,.65,.52),(4.22,2.50,.77),(-3.05,1.45,.59),(-2.41,1.87,.79),(-.8,1.98,.45),(.4,2.56,.89)]:
  ditch_reeds(x,y,.24,s)
  if r.random()<.8:rock(x+.12,y-.1,.20,.32+r.random()*.34)
 for i in range(86):
  x=r.uniform(-5.3,4.2);y=r.uniform(-2.7,2.5)
  if ((x+.53)/5.0)**2+((y+.02)/2.85)**2>.94 or min((q.x-x)**2+(q.y-y)**2 for q in ps)<.66:continue
  # Grouped buds in a handful of little lagoons, not uniform stamps.
  if min((xx-x)**2+(yy-y)**2 for xx,yy in [(-3.7,1.5),(-3,-1.5),(-.65,-1.85),(.85,1.95),(2.29,-1.7)])>1.15:continue
  lily(x,y,.245,r.uniform(.75,1.34))
 for x,y,rx,ry,off in [(-4.85,-1.97,.55,.34,.35),(-3.5,.98,.50,.22,3),(-2.1,-1.45,.63,.17,.03),(-1.05,-2,.37,.23,1.45),(-.27,-.45,.70,.28,-.4),(1.69,-1.9,.75,.26,1.57),(2.8,1.3,.57,.23,1.27),(3.57,-1.59,.40,.14,1.9),(-.4,1.9,.39,.17,.1)]:
  donut('Small interrupted moon reflections',x,y,.252,rx,ry,waterlight,.014,part=.48,phase=off)
 fly=mat('A few distant fireflies','edbe62',glow=.95,bump=0)
 for i in range(17):
  bx,by=r.choice([(-5,1.23),(-3.24,2.15),(3.6,1.67),(5.35,-1.11),(.7,-3.27)])
  orb('Subtle firefly',bx+r.uniform(-.43,.43),by+r.uniform(-.47,.47),r.uniform(.58,1.22),(.026,.026,.026),fly)
def snow_village():
 area('Warm winter sun',(-6,-3,8),(0,0,0),6.5,2470,"ffd9bf")
 area('Rose porcelain reflection',(6,-2,8),(0,0,0),9,1750,"e2d6f6")
 area('Bounced blue sky',(1,6,8),(1,0,0),7.7,2250,"d0ebfa")
 backing=mat('Frozen pale backdrop','b7bfd3','d0c5d5',.91,scale=.62)
 box('Required ground',(0,0),-.65,(200,200,.15),backing,.01)
 terrace(0,.0,.12,8.02,5.04,2.8,'winter')
 terrace(-1.33,2.65,.53,5.62,2.10,1.15,'winter')
 terrace(-4.33,2.76,.87,2.45,1.62,.54,'winter')
 terrace(4.33,1.43,.49,3.05,2.63,2.1,'winter')
 # A broad field winds round winter waters, not the previous overhead outline.
 pts=contour(-1.15,-1.12,2.40,1.42,3.81)
 slab('Carved spring stone plinth',pts,.235,.15,stone[0],stone[2],.091)
 slab('A pale inner rim',contour(-1.12,-1.10,2.18,1.27,3.8),.26,.12,lakeedge,stone[1],.074)
 slab('Warm spa waters',contour(-1.11,-1.10,1.97,1.12,3.79),.275,.10,pond,None,.053)
 for i in range(23):
  x,y=pts[(i*3+3)%80]; rock(x,y,.164,r.uniform(.24,.40),r.random()<.60)
 for x,y,aa,bb,ph in [(-1.27,-1.20,.88,.25,0),(-1.30,-1.12,.63,.19,1.2),(-2,-.71,.41,.15,.3),(.18,-1.34,.31,.18,2.8),(-1.37,-1.28,.35,.12,1.2)]:
  donut('Quiet warm spring ripples',x,y,.286,aa,bb,waterlight,.012,part=.53,phase=ph)
 # Recessed clay walkways and pavers are curved resting surfaces, not UI ribbons.
 ps1=lane('Village front lane',[(-7.23,-2.10),(-5.78,-1.71),(-4.48,-.29),(-3.62,.32),(-2.1,.49),(-.54,.59),(1.34,.59),(3.50,.37),(5.58,.64),(6.85,1.42)],.158,1.06,pale)
 ps2=lane('Outer spring lane',[(-7.04,-3.12),(-5.34,-3.24),(-3.81,-2.95),(-2.75,-2.58),(-1.24,-2.74),(.60,-2.59),(2.5,-1.81),(3.45,-.79),(3.55,.31)],.157,.99,pale)
 for i,q in enumerate(arcpts(ps1,.56)[1:-2]+arcpts(ps2,.55)[1:-2]):
  xx,yy=q.x,q.y
  if abs(xx-3.0)<.8 and yy>.01:continue
  for j in range(2):
   xx0=xx+r.uniform(-.14,.12);yy0=yy+r.uniform(-.25,.25)
   if r.random()>.17:
    o=orb('Rounded paver showing through compacted snow',xx0,yy0,.173,(r.uniform(.14,.24),r.uniform(.09,.14),.023),r.choice(stone),r.uniform(-.4,.3))
 for xx,yy,z,sz in [(-4.09,3.19,.88,1.02),(-1.53,2.44,.55,1.23),(3.88,2.08,.51,1.04),(5.66,1.69,.51,.78)]:
  cottage(xx,yy,z,sz,'bath')
 # Steps down to court. Placement makes the terrain structure visible.
 for x,y,z,h in [(-5.54,1.28,.70,.31),(-3.99,1.32,.55,.22),(-2.57,1.12,.38,.21),(-.09,1.34,.35,.23),(2.76,.75,.35,.19),(4.81,.39,.34,.17)]:
  for i in range(3):
   zz=z-i*.085
   box('Clay treads down terrace',(x,y-i*.21),zz,(.65-i*.08,.31,h-i*.014),stone[(i+1)%3],.059)
  if x<-2.9:rock(x-.44,y-.11,z-.32,.37,True)
 tub(1.62,-1.52,.14,.94);tub(2.85,-2.19,.14,1.02)
 tub(-5.72,-.17,.14,.64)
 for x,y,z,s in [(-.93,-.90,.68,1.12),(-1.62,-1.32,.82,1.36),(.10,-1.40,.66,.79),(1.61,-1.52,.90,.82),(2.88,-2.19,.96,.77),(-5.72,-.17,.73,.52),(-.72,2.68,2.95,.58)]:
  steam(x,y,z,s)
 flags(5.32,-1.19,.14,.94)
 flags(-4.8,2.30,.88,.67)
 for x,y,z,sz in [(-6.23,1.24,.17,.98),(-5.64,3.51,.88,1.0),(-3.11,3.96,.88,.75),(-2.41,3.89,.55,.89),(0.36,3.79,.55,1.24),(2.02,3.58,.55,1.00),(4.72,3.34,.51,.98),(6.48,2.37,.51,1.12),(-6.22,-2.78,.14,.72),(5.58,-2.83,.14,.93),(6.50,-2.14,.14,.95),(-.7,-3.49,.14,.73)]:
  tree(x,y,z,sz,'plum')
 for x,y,z,s in [(-7.32, .12,.15,1),(-6.43,1.03,.16,1.00),(-5.74,.78,.15,.69),(-4.70,-.88,.15,.76),(-4.43,-2.11,.15,.80),(-3.72,-1.22,.15,.64),(-3.91,-3.63,.15,.82),(-2.45,-3.76,.15,.69),(-.22,-4.05,.15,.85),(1.1,-3.42,.15,.88),(2.16,-3.69,.15,.78),(3.69,-2.94,.15,1.15),(4.82,-2.95,.15,.9),(5.62,-1.98,.15,.64),(6.05,-2.55,.15,.67),(6.63,-1.86,.15,.99),(6.34,.04,.14,.85),(6.11,2.55,.51,.79),(4.68,2.97,.51,.78),(2.71,3.11,.51,.75),(-.28,3.75,.55,.84),(-2.91,3.66,.88,.97),(-4.93,3.64,.89,.85)]:
  for i in range(3):
   px,py=x+r.uniform(-.32,.32)*s,y+r.uniform(-.16,.25)*s; rock(px,py,z,r.uniform(.25,.78)*s,True)
  if r.random()<.83:
   flowers(x+.4*s,y+.05,z,s*.63,3)
 for i,(x,y,h) in enumerate([(1.74,-3.04,.16),(-6.0,-3.53,.16),(4.4,-1.26,.16),(-4.59,.69,.16),(2.22,1.13,.5),(2.53,-2.83,.16)]):
  for j in range(5):
   a=j*.15
   orb('Small trail prints',x+a,y+math.sin(j*.59)*.105,h,(.038,.069,.015),stone[i%3],r.random()*.3)
 for xx,yy,zz,s in [(-3.75,-.82,.15,.52),(1.17,-2.33,.16,.52),(5.55,-.15,.15,.43)]:
  cy('Small buckets',xx,yy,zz+.15*s,.18*s,.23*s,.27*s,wood[1],12,.037*s)
  donut('Bucket lip',xx,yy,zz+.284*s,.206*s,.206*s,dark,.018*s)

if snow:snow_village()
else:pond_forest()
# A very subtle optical glow for lanterns. We preserve a readable central play plane.
sc.use_nodes=True
n=sc.node_tree.nodes;l=sc.node_tree.links
n.clear();a=n.new('CompositorNodeRLayers');g1=n.new('CompositorNodeGlare');g1.glare_type='FOG_GLOW';g1.quality='HIGH';g1.threshold=1.6 if not snow else 2.7;g1.size=7;g1.mix=-.82
out=n.new('CompositorNodeComposite');l.new(a.outputs['Image'],g1.inputs['Image']);l.new(g1.outputs['Image'],out.inputs['Image'])
sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGB';sc.render.image_settings.compression=35
sc.render.filepath=str(P/('G200_萤火幽林_橡果灯工坊_新概念.png' if not snow else 'G250_冬雪山谷_雪谷暖泉村_新概念.png'))
print('READY',mode,len(bpy.data.objects),flush=True)
bpy.ops.render.render(write_still=True)
