"""M8 sprite sheet segmentation, offline only. Pure stdlib PNG RGBA8 (noninterlaced).
Input: 4 x 4 poses (rows A1 A2 B1 B2, cols idle windup release death).
Outputs: transparent intermediate frames in research; no production assets touched.
"""
from __future__ import annotations
from pathlib import Path
from collections import deque, Counter
from array import array
from hashlib import sha256
import argparse, json, struct, math, zlib, statistics

ROWS=("a1","a2","b1","b2")
POSES=("idle","windup","release","death")

def read_png(path):
    b=path.read_bytes()
    if b[:8]!=b"\x89PNG\r\n\x1a\n": raise ValueError("expected PNG")
    n=8; raw=[]
    while n<len(b):
        size,typ=struct.unpack_from(">I4s",b,n);chunk=b[n+8:n+8+size];n+=size+12
        if typ==b'IHDR':
            w,h,depth,color,comp,filter_,interlace=struct.unpack(">2I5B",chunk)
            if (depth,color,comp,filter_,interlace)!=(8,6,0,0,0):raise ValueError("expected RGBA8 noninterlaced")
        elif typ==b'IDAT':raw.append(chunk)
        elif typ==b'IEND':break
    data=zlib.decompress(b''.join(raw));step=w*4;p=bytearray(w*h*4);prev=bytearray(step)
    for y in range(h):
        ofs=y*(step+1);mode=data[ofs];cur=bytearray(data[ofs+1:ofs+1+step])
        if mode==1:
            for j in range(4,step):cur[j]=(cur[j]+cur[j-4])&255
        elif mode==2:
            for j in range(step):cur[j]=(cur[j]+prev[j])&255
        elif mode==3:
            for j in range(step):
                a=cur[j-4] if j>=4 else 0
                cur[j]=(cur[j]+((a+prev[j])//2))&255
        elif mode==4:
            for j in range(step):
                a=cur[j-4] if j>=4 else 0;b=prev[j];c=prev[j-4] if j>=4 else 0
                q=a+b-c;pa,pb,pc=abs(q-a),abs(q-b),abs(q-c)
                cur[j]=(cur[j]+(a if pa<=pb and pa<=pc else b if pb<=pc else c))&255
        elif mode!=0:raise ValueError(mode)
        p[y*step:(y+1)*step]=cur;prev=cur
    return w,h,p

def write_png(path,w,h,p):
    stride=w*4;packet=b'\x89PNG\r\n\x1a\n'
    def chunk(typ,data):return struct.pack('>I',len(data))+typ+data+struct.pack('>I',zlib.crc32(typ+data)&0xffffffff)
    packet+=chunk(b'IHDR',struct.pack('>2I5B',w,h,8,6,0,0,0));packet+=chunk(b'IDAT',zlib.compress(b''.join(b'\0'+bytes(p[y*stride:(y+1)*stride]) for y in range(h)),9));packet+=chunk(b'IEND',b'')
    path.write_bytes(packet)

def components(w,h,rgba,threshold):
    # 4-connected core avoids adjacent wisps accidentally joining two characters.
    # Retain only strong-alpha component cores here; recover genuine anti-aliased
    # edges separately by distance-limited expansion.
    alpha=rgba[3::4]
    labels=array("i",[-1])*(w*h);out=[]
    for i,a in enumerate(alpha):
        if a<threshold or labels[i]!=-1:continue
        tag=len(out);labels[i]=tag;queue=deque([i])
        pixels=[];minx,maxx,miny,maxy=w,-1,h,-1;sx=sy=0
        while queue:
            j=queue.popleft();x=j%w;y=j//w;pixels.append(j);sx+=x;sy+=y
            minx=min(minx,x);maxx=max(maxx,x);miny=min(miny,y);maxy=max(maxy,y)
            for k in (j-1 if x>0 else -1, j+1 if x+1<w else -1,j-w if y>0 else -1,j+w if y+1<h else -1):
                if k>=0 and alpha[k]>=threshold and labels[k]==-1:
                    labels[k]=tag;queue.append(k)
        out.append({"tag":tag,"n":len(pixels),"bounds":[minx,miny,maxx+1,maxy+1],"centroid":[round(sx/len(pixels),1),round(sy/len(pixels),1)],"pixels":pixels})
    return out,labels

def measure(w,h,p):
    alpha=p[3::4]
    print("size",w,h,"alpha quantiles",sorted(Counter(alpha).items(),key=lambda q:-q[1])[:16])
    for threshold in [128,192,240]:
        comps,_=components(w,h,p,threshold)
        print("alpha",threshold,"components",len(comps))
        for c in sorted(comps,key=lambda o:o['n'],reverse=True)[:25]:print(c['n'],c['bounds'],c['centroid'])

# Artist-supplied cells are not cut at nominal boundaries: a staff or ball can
# legitimately overhang into an adjacent nominal column but remain disconnected.
# These manually reviewed x foot anchors are the midpoint of the real standing
# feet (basketball excluded), or body base on a sleeping/healing blob.
FOOT_X={"deepseek":[[182,474,778,1074],[182,477,774,1071],[175,466,777,1072],[171,478,783,1071]],
        "healer":[[149,443,746,1073],[151,447,745,1081],[151,447,747,1083],[151,448,741,1075]],
        "bigmouth":[[183,487,807,1121],[181,481,800,1118],[177,485,799,1122],[176,486,806,1120]],
        "longneck":[[177,472,765,1069],[177,468,765,1070],[180,458,759,1061],[177,459,750,1064]],
        "bell":[[159,465,767,1070],[159,467,767,1082],[158,469,764,1077],[151,465,768,1081]],
        "claude":[[151,475,735,1119],[141,468,760,1116],[151,460,748,1110],[151,467,751,1121]],
        "fog":[[181,540,901,1263],[184,548,907,1265],[183,532,886,1265],[184,540,903,1263]],
        "mushroom":[[145,440,746,1037],[142,441,744,1044],[145,442,743,1044],[141,440,741,1047]]}
CANVAS=128
ANCHOR_X=64
ANCHOR_Y=116

def extract(w,h,rgba,comps,actor,grid=(4,4)):
    # Strong connected contours, plus true anti-aliased 2 px perimeter (not the
    # broad translucent hallucinated chroma outside the silhouette).
    count=grid[0]*grid[1]
    primary=sorted(comps,key=lambda o:o['n'],reverse=True)[:count]
    if len(primary)!=count or min(c['n'] for c in primary)<1000:raise ValueError("expected complete substantial cores")
    group={}
    for c in primary:
        x,y=c['centroid'];cell=(int(y/(h/grid[0])),int(x/(w/grid[1])))
        if cell in group or not all(0<=i<n for i,n in zip(cell,grid)):raise ValueError(("ambiguous centroid",cell))
        group[cell]={"primary":c,"pieces":[c],"removed_extras":[]}
    for c in comps:
        if c in primary or c['n']<250:continue
        x,y=c['centroid'];cell=(int(y/(h/grid[0])),int(x/(w/grid[1])))
        if cell not in group:raise ValueError(("detached large asset",c['bounds']))
        # Source cat has a separate thrown fire-carrot graphic in each release
        # cell. The live M8 ballistic projectile is already rendered by the
        # battle. Keep the authored pose, not a doubled floating projectile.
        if actor=="claude" and grid==(4,4) and cell[1]==2:
            group[cell]["removed_extras"].append(c)
        else:group[cell]["pieces"].append(c)
    for cell,o in group.items():
        # Restrict to each core's 2px outer halo. This is independent of nominal
        # grid and therefore cannot crop the long healer staff.
        mask=set(k for c in o["pieces"] for k in c["pixels"])
        expanded=set(mask)
        for j in mask:
            x,y=j%w,j//w
            for dx,dy in ((-1,0),(1,0),(0,-1),(0,1),(-1,-1),(-1,1),(1,-1),(1,1),(-2,0),(2,0),(0,-2),(0,2)):
                u,v=x+dx,y+dy
                if 0<=u<w and 0<=v<h and rgba[4*(v*w+u)+3]>=28:expanded.add(v*w+u)
        xs=[i%w for i in expanded];ys=[i//w for i in expanded]
        x0,y0,x1,y1=min(xs),min(ys),max(xs)+1,max(ys)+1
        width,height=x1-x0,y1-y0
        image=bytearray(width*height*4)
        for j in expanded:
            u,v=j%w-x0,j//w-y0
            target=(v*width+u)*4;src=j*4
            image[target:target+4]=rgba[src:src+4]
        o.update({"bounds":[x0,y0,x1,y1],"image":image,"size":[width,height]})
    return group

def transform(item,foot_x,foot_y,scale):
    # Exact alpha-weighted area resampling. No stretched aspect and no red RGB
    # fringe from invisible pixels. Pixel rectangle coordinates, not centres.
    x0,y0,x1,y1=item["bounds"];width,height=item["size"];p=item["image"]
    result=bytearray(CANVAS*CANVAS*4)
    for y in range(CANVAS):
        a=(y-ANCHOR_Y)/scale+foot_y-y0;b=a+1/scale
        q=range(max(0,math.floor(a)),min(height,math.ceil(b)))
        if not q:continue
        for x in range(CANVAS):
            u=(x-ANCHOR_X)/scale+foot_x-x0;v=u+1/scale
            xs=range(max(0,math.floor(u)),min(width,math.ceil(v)))
            if not xs:continue
            r=g=bv=alpha=0.
            for py in q:
                dy=max(0.,min(b,py+1)-max(a,py))
                for px in xs:
                    dx=max(0.,min(v,px+1)-max(u,px));j=4*(py*width+px)
                    a_weight=dx*dy*p[j+3]
                    if not a_weight:continue
                    alpha+=a_weight;r+=p[j]*a_weight;g+=p[j+1]*a_weight;bv+=p[j+2]*a_weight
            aa=min(255,round(alpha*scale*scale))
            if aa>=4 and alpha>0:
                i=4*(y*CANVAS+x)
                result[i:i+4]=bytes([round(r/alpha),round(g/alpha),round(bv/alpha),aa])
    return result

def alpha_box(w,h,p,threshold=4):
    core=[i for i,a in enumerate(p[3::4]) if a>=threshold]
    return [min(x%w for x in core),min(x//w for x in core),max(x%w for x in core)+1,max(x//w for x in core)+1] if core else []

def cut(actor,src,w,h,p,out,feet):
    frames=extract(w,h,p,components(w,h,p,128)[0],actor)
    extra_source=None
    if actor=="claude":
        death_path=src.parent.parent/"source-variants"/"root"/"claude_death.png"
        if death_path.is_file():
            dw,dh,dp=read_png(death_path)
            extra=extract(dw,dh,dp,components(dw,dh,dp,128)[0],actor,(2,2))
            normal=min(w/4/(dw/2),h/4/(dh/2))
            extra_source={"path":death_path.relative_to(src.parent.parent).as_posix(),"sha256":sha256(death_path.read_bytes()).hexdigest(),"size":[dw,dh],"cell_normalization":normal}
            for i,fx in enumerate([390,1100,410,1135]):
                replacement=extra[i//2,i%2]
                replacement.update({"alternate":extra_source,"manual_foot":[fx,replacement["primary"]["bounds"][3]],"normalization":normal})
                frames[i,3]=replacement
    if actor not in feet:raise ValueError("manual feet not reviewed: "+actor+" (use --feet-json, see --measure)")
    if len(feet[actor])!=4 or any(len(row)!=4 for row in feet[actor]):raise ValueError("expected four rows, four foot anchors")
    audit={"source":src.name,"source_sha256":sha256(src.read_bytes()).hexdigest(),"source_size":[w,h],"canvas":[128,128],"anchor":[64,116],"method":"alpha128 main connected core, substantial detached pieces preserved, true 2px halo alpha>=28, exact premultiplied area transform, output alpha<4=0","rows":[]}
    grid=bytearray(512*512*4)
    if extra_source:audit["supplemental_sources"]=[extra_source]
    out.mkdir(parents=True,exist_ok=True)
    plans=[]
    for row,row_name in enumerate(ROWS):
        limits=[1.]
        pose_reports=[]
        for col in range(4):
            o=frames[row,col]
            foot=o.get("manual_foot",feet[actor][row][col])
            foot_x,foot_y=map(int,foot) if isinstance(foot,list) else (int(foot),o["primary"]["bounds"][3])
            norm=o.get("normalization",1.)
            x0,y0,x1,y1=o["bounds"]
            if not x0<foot_x<x1:raise ValueError("manual foot outside body")
            limits.extend([(ANCHOR_Y-3)/max(1,(foot_y-y0)*norm),(ANCHOR_X-3)/max(1,(foot_x-x0)*norm),(CANVAS-3-ANCHOR_X)/max(1,(x1-foot_x)*norm),(CANVAS-3-ANCHOR_Y)/max(1,(y1-foot_y)*norm)])
            pose_reports.append({"pose":POSES[col],"source_alpha_bounds":o["bounds"],"source_core_bounds":o["primary"]["bounds"],"detached":[c["bounds"] for c in o["pieces"][1:]],"removed_source_projectiles":[c["bounds"] for c in o["removed_extras"]],"source_foot":[foot_x,foot_y],"source_normalization":norm,"alternate_source":o.get("alternate",{})})
        plans.append({"row":row_name,"max_scale":min(limits),"scale":min(limits),"poses":pose_reports})
    # Preserve visible stage progression. Broad second-stage staff/leaves may
    # force scaling; lower stage1's uniform scale only if projected E2 would
    # actually appear shorter, including native E1/E2 1.08/1.15 visual scale.
    for i in (0,2):
        a,b=plans[i:i+2]
        x0,y0,x1,y1=a["poses"][0]["source_core_bounds"];ha=y1-y0
        x0,y0,x1,y1=b["poses"][0]["source_core_bounds"];hb=y1-y0
        target=(b["scale"]*hb*1.15)/(max(1,ha)*1.08*1.03)
        a["scale"]=min(a["scale"],target)
    for row,plan in enumerate(plans):
        row_name=plan["row"];scale=plan["scale"];pose_reports=plan["poses"]
        for col,meta in enumerate(pose_reports):
            rgba=transform(frames[row,col],*meta["source_foot"],scale*meta["source_normalization"])
            meta["actual_pixel_scale"]=scale*meta["source_normalization"]
            name=f"{row_name}_{meta['pose']}.png"
            bounds=alpha_box(128,128,rgba)
            if not bounds or min(bounds[0],bounds[1],128-bounds[2],128-bounds[3])<2:raise ValueError("output edge clip: "+name+str(bounds))
            meta.update({"file":name,"pixel_bounds":bounds})
            write_png(out/name,128,128,rgba)
            for y in range(128):
                k=(512*(row*128+y)+col*128)*4
                grid[k:k+512]=rgba[y*512:(y+1)*512]
        audit["rows"].append({"id":row_name,"uniform_scale":scale,"max_fit_scale":plan["max_scale"],"poses":pose_reports})
    write_png(out/"contact-sheet.png",512,512,grid)
    (out/"cut-audit.json").write_text(json.dumps(audit,ensure_ascii=False,indent=2),encoding="utf-8")
    print(actor,"written",out,"row scales",[(r["id"],round(r["uniform_scale"],4)) for r in audit["rows"]])

def main():
    parser=argparse.ArgumentParser();parser.add_argument("actor",nargs="+");parser.add_argument("--measure",action="store_true")
    parser.add_argument("--feet-json",type=Path,help="JSON {actor:[[x or [x,y], ... (4 poses)], ... (4 rows)]}; reviewed actual source pixel anchors")
    a=parser.parse_args();root=Path(__file__).resolve().parent
    feet={**FOOT_X,**(json.loads(a.feet_json.read_bytes()) if a.feet_json else {})}
    for actor in a.actor:
        if actor not in ("deepseek","healer","bigmouth","longneck","mushroom","fog","bell","claude"):raise ValueError(actor)
        src=root/"sources"/(actor+".png")
        w,h,p=read_png(src)
        print("source",src)
        if a.measure:measure(w,h,p)
        else:cut(actor,src,w,h,p,root/'cut-preview'/actor,feet)

if __name__=="__main__":main()
