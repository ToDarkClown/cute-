extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m3_map_blueprints.gd
## Hand-authored isolated M3 fixtures. Cells are [x,y]; prop triples are
## [C2 registered art index,x,y]; decor tuples are [C2 ground-art index,px,py,width].
## Lengths count edges; counts = unique road tiles, solid prop tiles, free-at-start.
const SAMPLES = {
	"S1": {"name":"\u6298\u8fd4\u8c37","paths":[[[0,4],[2,4],[2,1],[10,1],[10,4],[5,4],[5,6],[12,6],[12,3],[14,3]]],"fac":[[9,4]],"boxes":[[3,3],[7,5],[11,2]],"seals":[[6,3],[8,2]],"reserve":[14,2],"props":[[0,0,6],[3,3,5],[1,3,0],[2,5,2]],"decor":[[0,500,462,85],[0,695,69,110],[2,123,468,20],[2,197,449,23]],"high":[4,2],"edges":["west"],"exit":"east","lengths":[35],"counts":[36,11,67]},
	"S2": {"name":"\u53cc\u6e7e\u56de\u4ed3","paths":[[[2,0],[2,1],[10,1],[10,3],[3,3],[3,4],[0,4]],[[12,7],[12,5],[8,5],[8,6],[3,6],[3,4],[0,4]]],"fac":[[8,1],[8,6]],"boxes":[[5,2],[6,5],[11,4]],"seals":[[8,2],[9,4]],"reserve":[0,3],"props":[[5,12,1],[0,1,6],[1,5,0],[8,6,4],[3,13,5]],"decor":[[0,670,68,99],[0,295,459,90],[2,202,467,20],[2,719,453,24]],"high":[6,2],"edges":["north","south"],"exit":"west","lengths":[22,17],"counts":[37,15,62]},
	"S3": {"name":"\u56db\u9762\u62a4\u4ed3","paths":[[[0,2],[3,2],[3,4],[7,4]],[[14,6],[11,6],[11,4],[7,4]],[[9,0],[9,2],[6,2],[6,4],[7,4]],[[3,7],[3,6],[8,6],[8,4],[7,4]]],"fac":[[3,2],[11,6],[7,2],[5,6]],"boxes":[[2,3],[10,5],[7,5]],"seals":[[5,3],[9,3]],"reserve":[7,3],"props":[[4,0,5],[0,2,0],[5,11,1],[3,13,3],[8,5,1]],"decor":[[0,120,461,73],[0,742,67,105],[2,140,378,23],[2,253,145,21],[2,789,354,20]],"high":[4,3],"edges":["west","east","north","south"],"exit":"interior","lengths":[9,9,8,9],"counts":[34,17,63]},
	"TN": {"name":"\u5357\u5165\u5317\u51fa","paths":[[[2,7],[2,2],[9,2],[9,0]]],"fac":[[6,2]],"boxes":[[3,3],[8,4],[10,5]],"seals":[[7,3]],"reserve":[8,0],"props":[],"decor":[],"high":[5,4],"edges":["south"],"exit":"north"},
	"TS": {"name":"\u5317\u5165\u5357\u51fa","paths":[[[2,0],[2,5],[9,5],[9,7]]],"fac":[[6,5]],"boxes":[[3,3],[8,4],[10,5]],"seals":[[7,3]],"reserve":[8,7],"props":[],"decor":[],"high":[5,4],"edges":["north"],"exit":"south"},
	"TW": {"name":"\u897f\u5165\u897f\u51fa","paths":[[[0,1],[9,1],[9,6],[0,6]]],"fac":[[6,1]],"boxes":[[3,3],[8,4],[10,5]],"seals":[[7,3]],"reserve":[0,5],"props":[],"decor":[],"high":[5,4],"edges":["west"],"exit":"west"},
}

static func get_spec(sample:String)->Dictionary:
	if sample=="S3i":
		var spec:Dictionary=SAMPLES["S3"].duplicate(true)
		spec.name="\u5730\u95e8\u62a4\u4ed3"
		spec.paths[0][0]=[1,2]
		spec.boxes[0]=[2,4]
		spec.edges[0]="interior"
		spec.lengths[0]=8
		spec.counts=[33,17,64]
		return spec
	if not SAMPLES.has(sample):return {}
	return SAMPLES[sample].duplicate(true)
