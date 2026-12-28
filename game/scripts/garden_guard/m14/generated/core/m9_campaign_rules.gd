extends RefCounted

## The new launch packet is opt-in and bound to the original frozen map, no
## authored level, original M8 policy, geometry, or permanent inventory edits.
const CAT_COST=5

static func capacity(gid:String,early:bool)->int:
	var n:=int(gid.substr(1))
	return 3 if n>=200 else (2 if n>=100 or (early and n>=31) else 1)

static func schedule(gid:String,total:int,early:bool)->Array:
	if int(gid.substr(1))<=2:return []
	var cap:=capacity(gid,early)
	if cap==1 or total<=3:return [1]
	if cap==2:return [1,mini(total-2,maxi(2,(total+1)/3+int(total in [6,7])))]
	var d2:=maxi(2,(total+1)/3)
	return [1,d2,mini(total-2,maxi(d2+1,(total+3)/2))]
