extends RefCounted
## M16 independent HD life source. Stage battle art and original F1 remain unchanged.
const BASE := "res://data/m14/runtime/m16_corgi_life/"
const CELL := 384
const COLS := 7
const COUNT := 22
const SEQUENCES := {"idle": [0, 0, 7, 0], "move": [10, 11, 12, 13], "attack": [1, 2, 0], "skill": [9, 8, 6, 0], "hurt": [2, 1, 0], "death": [1, 14, 15, 16], "retreat": [1, 14, 15], "celebrate": [0, 4, 5, 7, 0], "brace": [1, 6, 9], "land": [8, 9, 1, 0], "walk": [10, 11, 12, 13], "eat": [21, 18, 19, 20, 19, 21], "held": [8, 4, 8, 4], "drowsy": [0, 7, 14, 14], "sleep_start": [7, 14, 15], "sleep_loop": [15, 16, 17, 16], "wake": [17, 14, 3, 0], "pet_start": [0, 7, 3], "pet_loop": [3, 7, 3, 7], "pet_end": [3, 7, 0], "play": [4, 5, 8, 9, 7, 0], "m12_bite": [1, 2, 0], "m12_paw": [4, 5, 0], "m12_bump": [9, 8, 6, 0], "m12_hurt": [2, 1, 0], "m12_down": [1, 14, 15, 16], "m12_restore": [16, 14, 3, 0], "heal": [7, 4, 0], "aura": [7, 0]}
const MOUTH := [Vector2(-25.81, 8.53), Vector2(-28.86, 26.83), Vector2(-34.96, 16.27), Vector2(-30.85, 20.73), Vector2(-24.87, 10.64), Vector2(-26.16, 15.10), Vector2(-26.51, 37.86), Vector2(-28.04, 12.28), Vector2(-36.13, 11.74), Vector2(-21.68, 31.13), Vector2(-25.99, 7.42), Vector2(-24.94, 7.42), Vector2(-24.81, 7.42), Vector2(-24.81, 7.16), Vector2(-25.99, 23.17), Vector2(-26.51, 23.96), Vector2(-26.91, 24.49), Vector2(-26.77, 23.17), Vector2(-23.76, 31.05), Vector2(-26.38, 10.84), Vector2(-28.22, 9.79), Vector2(-27.04, 11.10)]
const EAR_ROOT := [Vector2(0.47, -11.41), Vector2(-3.75, 6.89), Vector2(-3.52, -4.14), Vector2(0.82, -0.62), Vector2(-0.47, -12.12), Vector2(-1.06, -7.19), Vector2(-2.11, 2.20), Vector2(-2.93, -10.01), Vector2(-2.06, -0.65), Vector2(1.55, 15.64), Vector2(0.26, -7.27), Vector2(0.52, -7.27), Vector2(0.92, -7.27), Vector2(0.66, -7.54), Vector2(-0.26, 5.06), Vector2(-0.79, 7.16), Vector2(-1.18, 9.26), Vector2(-1.05, 7.42), Vector2(-4.33, 1.91), Vector2(0.39, -5.17), Vector2(-0.39, -6.49), Vector2(0.26, -4.39)]
const FOOT := [Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 44.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00), Vector2(0.00, 51.00)]

static func active()->bool:
 var args:=OS.get_cmdline_user_args()
 return "--m12-art-v1" not in args and (Engine.get_meta("garden_guard_player",false)==true or ("--test-user" in args and ("--m16-life" in args or "--m16-wardrobe" in args)))

# Center-relative in the authored 128-unit pose grid; callers apply native HD scale and flip.
static func anchor(clip:String,frame:int,what:String)->Vector2:
 var sequence:Array=SEQUENCES.get(clip,SEQUENCES.idle)
 var i:int=sequence[clampi(frame,0,sequence.size()-1)]
 match what:
  "mouth":return MOUTH[i]
  "foot":return FOOT[i]
  "ear_root":return EAR_ROOT[i]
 return Vector2.INF

static func wardrobe_points()->Dictionary:
 var out:Dictionary={}
 for clip:String in SEQUENCES:
  var indexed:Dictionary={}
  for i:int in SEQUENCES[clip].size():
   var p:=anchor(clip,i,"ear_root")
   indexed[str(i)]={"head":{"position":[p.x,p.y],"rotation_deg":0.0,"scale":[1.0,1.0],"layer":"front"},"aura":{"position":[0,8]}}
  out[clip]=indexed
 return out
