"""Offline sample of all real equipped-skin sizes at a new Q terminal. Independent of Godot startup."""
import base64, functools, math, zlib
def center(k):return (60+56*(k%15),88+56*(k//15))
V={'south':(0,1),'north':(0,-1),'west':(-1,0),'east':(1,0)}
# Crop matches Godot get_used_rect (not an arbitrary rectangular stand-in for painted pixels).
@functools.lru_cache(256)
def _bits(blob):return zlib.decompress(base64.b64decode(blob))
def scan(catalog,region,route):
    face=route['home_facing'];fx,fy=V[face];sx,sy=-fy,fx
    t=route['terminal_cell'];ex,ey=center(t)
    near=[(k,*center(k)) for k in range(120) if k!=t and math.dist(center(k),(ex,ey))<168]
    nroad=set(route['road_cells']);reserved=set(route.get('reserved_cells',[]))|{route['home_cell']}
    caps=[(ex+(sx*math.sin(a)-fx*.60*math.cos(a))*27*r,ey+(sy*math.sin(a)-fy*.60*math.cos(a))*27*r)
          for j in range(11) for a in (-math.pi/2+math.pi*j/10,) for r in (.18,.58,.88)]
    reports={};avoid=set()
    for skin,spec in catalog['homes'].items():
        if spec['region']!=region:continue
        view=spec['views'][face];d=catalog['sources'][view['path']];data=_bits(d['solid_mask_z64']);W,H=d['source_size'];stride=(W+7)//8
        l,u,r,b=d['tight_alpha_bbox'];w,h=r-l,b-u;prev=view['body_box'];lo=min(prev[0]/w,prev[1]/h)
        scale=min(math.sqrt(prev[0]*prev[1]/(w*h)),1.15*lo)
        s1=view['a'];s2=view['b'];mx=(s1[0]+s2[0])/2-l;my=(s1[1]+s2[1])/2-u
        best=None
        # Respect original whole-body size. The default screen coordinates are a PREVIEW, not a claim
        # the Godot adaptive solver has already run its final road/guard/treasure tests.
        for pen in (14,16,18,20,22,12,10,25,28,31,34,38):
            for off in (0,-1.5,1.5,-3,3,-5,5,-7.5,7.5,-10,10):
                X=max(1,min(959-w*scale,ex+fx*pen+sx*off-mx*scale));Y=max(1,min(538-h*scale,ey+fy*pen+sy*off-my*scale))
                def opaque(x,y):
                    px=math.floor((x-X)/scale)+l;py=math.floor((y-Y)/scale)+u
                    return 0<=px<W and 0<=py<H and bool(data[py*stride+px//8] & (128>>(px%8)))
                nc=sum(not opaque(x,y) for x,y in caps)
                covered={k for k,x,y in near if any(opaque(x+dx,y+dy) for dx,dy in ((0,0),(4,0),(-4,0),(0,4),(0,-4)))}
                hit_road=len(covered&nroad);feet=len(covered-nroad-reserved)
                # A pad below the opaque body will be reserved for every variation; don't cover another road.
                wcost=hit_road*1e5+nc*2e3+feet*800+abs(off)*3+abs(pen-14)
                if best is None or wcost<best[0]:best=(wcost,X,Y,covered,nc,hit_road)
                if wcost==0:break
            if best[0]==0:break
        _,X,Y,covered,capholes,other=best
        # An upward one-cell spur must remain visibly connected; verify instead of blindly
        # inheriting the bespoke P12 ribbon or P04 side branch. Search only whole-body shifts
        # and the exact uniform size interval allowed by the existing M32 original-model fit.
        exposed=None
        south_bay=route.get('home_spur') and face=='south' and route.get('home_junction') is not None
        jy=center(route['home_junction'])[1] if south_bay else 0
        exposed=jy-27-Y-h*scale if south_bay else None
        if (south_bay and exposed<9) or covered-nroad-reserved or capholes or other:
            original=scale
            resolved=False
            for weight in (1,.92,.82,.68,.50,.25,0):
                sc=lo+(original-lo)*weight
                widths=[0]+[sign*i*.5 for i in range(1,28) for sign in (-1,1)]
                for pen1 in sorted((i*.25 for i in range(32,145)),key=lambda v:abs(v-14)):
                    for shift in widths:
                        xx=max(1,min(959-w*sc,ex+fx*pen1+sx*shift-mx*sc))
                        yy=max(1,min(538-h*sc,ey+fy*pen1+sy*shift-my*sc));neck=jy-27-yy-h*sc if south_bay else None
                        if south_bay and neck<9:continue
                        def hit(x,y):
                            ix=math.floor((x-xx)/sc)+l;iy=math.floor((y-yy)/sc)+u
                            return 0<=ix<W and 0<=iy<H and bool(data[iy*stride+ix//8]&(128>>(ix%8)))
                        # Fast exact reject: the original losing foot is a mandatory sample of this pose, not an approximation.
                        if any(hit(x0+dx,y0+dy) for k,x0,y0 in near if k in covered and k not in reserved for dx,dy in ((0,0),(4,0),(-4,0),(0,4),(0,-4))):continue
                        if any(not hit(x,y) for x,y in caps):continue
                        cv={k for k,x,y in near if xx-5<=x<=xx+w*sc+5 and yy-5<=y<=yy+h*sc+5 and any(hit(x+dx,y+dy) for dx,dy in ((0,0),(4,0),(-4,0),(0,4),(0,-4)))}
                        if cv - reserved:continue
                        X,Y,covered,capholes,other,scale,exposed=xx,yy,cv,0,0,sc,neck;resolved=True;break
                    if resolved:break
                if resolved:break
        # Real map draw may move by small margins to cover the very last pixels. Keep body silhouettes
        # separate from solid props and treasure boxes (their health badge extends beyond foot cell).
        blocked=set(covered-nroad)
        rect=(X,Y,w*scale,h*scale)
        for k,x,y in near:
            if k in nroad:continue
            if abs(x-X-w*scale/2)<w*scale/2+13 and abs(y-Y-h*scale/2)<h*scale/2+12:blocked.add(k)
        prevent_items=[]
        for k,cx,cy in near:
            if k in nroad or k in reserved:continue
            for dx,dy in [(x,y) for x in (-21.,-12.,0.,12.,21.) for y in (-13.,0.,14.,22.)]+[(24.,-28.),(15.,-21.)]:
                ix=math.floor((cx+dx-X)/scale)+l;iy=math.floor((cy+dy-Y)/scale)+u
                if 0<=ix<W and 0<=iy<H and data[iy*stride+ix//8]&(128>>(ix%8)):prevent_items.append(k);break
        avoid.update(blocked)
        rect=[round(a,3) for a in rect];door=[[round(X+(pt[0]-l)*scale,3),round(Y+(pt[1]-u)*scale,3)] for pt in (s1,s2)]
        reports[skin]={'skin_id':skin,'path':view['path'],'facing':face,'world_rect':rect,'source_crop':[l,u,w,h],'source_size':[W,H],
                       'sill_world':door,'body_reference':prev,'terminal_cell':t,'natural_door':True,'cap_uncovered_samples':capholes,'other_road_footprints':other,'avoid_cells':sorted(blocked),'covered_legal_foot_cells':sorted(covered-nroad-reserved),'treasure_envelope_conflicts':sorted(prevent_items),'exposed_south_spur_px':round(exposed,3) if exposed is not None else None}
    default=reports['s74_landmark_home_'+region+'_default'].copy()
    default.update(skins_checked=len(reports),skin_fits=reports,fit_kind='M32 original whole-body uniform fit; offline full-resolution alpha (confirm in native Godot)')
    return default,sorted(avoid)
