extends RefCounted
## Original miniature cloisonné pins. Vector master, lazily rasterized at 2x,
## maximum seven immutable textures. Display only; never grants an honor.
const TITLES := {
	"spring": "梨花初晴", "summer": "荷湾清响", "autumn": "麦穗归仓",
	"forest": "萤灯夜航", "snow": "雪松星夜", "ancient": "玉门寻根",
	"graduation": "花园守护者"}
const STORIES := {
	"spring":"一枚还沾着春泥的萝卜，别着田埂上第一朵梨花。",
	"summer":"荷叶把溪声托起，水面上刚好留下小鱼的尾纹。",
	"autumn":"三束垂下的麦穗，用丰收镇集市的红绳系好。",
	"forest":"借一盏林间小灯，把走过的夜路留给后来的人。",
	"snow":"风雪停住的一刻，星星落在了山谷最高的松梢。",
	"ancient":"玉石门边盘起了新根，旧钥匙上也长出了小叶。",
	"graduation":"六片土地，各留一笔。一路回望，最初的萝卜田已经开满了花。"}
# fabric shadow, rim, sky, enamel, accent
const PALETTES := {
	"spring":["695440","f7d38a","e9ecc2","6a9560","d4775e"],
	"summer":["385f67","ebd6a0","c9e7df","408f92","db9181"],
	"autumn":["724136","ffd28c","f6ddb3","b56c44","ad5442"],
	"forest":["3c4356","cfbd8a","49566d","45655f","e6b96e"],
	"snow":["465d6f","ead9b0","d9e9ec","6c9c9e","a57091"],
	"ancient":["424e47","d9c382","b7ccac","607b69","a98057"],
	"graduation":["584332","fae1a0","e5edc5","59814d","c96a48"]}
const SHAPES := {
	"spring":"M121 20 Q132 13 143 24 Q168 18 180 42 Q205 45 210 68 Q232 87 220 109 Q234 133 215 151 Q213 179 189 188 Q179 213 153 211 Q130 228 109 211 Q83 213 72 193 Q47 187 44 164 Q21 148 32 124 Q20 101 35 82 Q36 55 60 47 Q70 22 96 27 Q109 13 121 20Z",
	"summer":"M128 16 C153 18 177 35 194 55 C212 75 228 99 222 127 Q215 177 162 201 Q141 210 128 219 Q116 209 94 201 Q42 180 34 136 C22 102 44 71 65 50 Q96 20 128 16Z",
	"autumn":"M65 40 Q108 14 169 24 L205 46 L221 107 Q222 165 187 190 Q158 211 129 222 Q98 214 73 196 Q38 170 32 116 L46 64Z",
	"forest":"M128 14 Q149 32 171 32 L195 47 Q203 68 218 83 L217 117 Q229 151 196 180 Q179 202 155 203 L127 222 L102 206 Q78 207 60 188 Q37 169 34 145 L37 106 L31 85 L54 62 L64 42 Q98 34 128 14Z",
	"snow":"M128 14 L156 29 L187 31 L204 55 L224 76 L221 104 L229 129 L211 154 L204 183 L176 194 L154 212 L127 213 L100 219 L78 201 L50 190 L43 160 L27 138 L34 109 L32 81 L54 59 L67 33 L98 30Z",
	"ancient":"M65 31 Q99 22 128 16 Q159 22 191 31 L214 55 L221 146 L197 181 L160 209 L128 221 L94 207 L58 183 L35 149 L40 57Z",
	"graduation":"M128 13 L155 24 L181 21 L195 43 L216 52 L217 79 L232 101 L224 127 L227 150 L208 167 L198 190 L172 194 L151 213 L127 210 L102 219 L82 200 L56 192 L48 168 L30 151 L34 124 L25 101 L40 79 L41 54 L64 43 L77 24 L104 26Z"}
const SPRING := """
<path fill="#b3ca86" d="M44 130Q81 101 115 125T210 123L198 170Q145 202 92 185Z"/>
<path fill="#86ab72" d="M43 153Q73 120 115 144T208 139L190 164Q142 196 97 179Z"/>
<g fill="none" stroke="#678853" stroke-width="2"><path d="M57 145q10-18 22-21m-10 13q-2-9 2-15m-9 22q10 0 14-5M169 143q4-18 16-26m-11 18q10-3 15-11"/></g>
<g stroke="#5e6e47" stroke-width="3" stroke-linejoin="round"><path fill="#6d9c55" d="M130 98Q107 76 117 54Q138 61 139 88Q137 60 160 50Q166 73 146 93Q159 73 176 78Q160 101 145 101Z"/><path fill="#a7c576" d="M131 96Q99 95 100 74Q123 74 137 99Z"/></g>
<path fill="#d58069" stroke="#87513c" stroke-width="4" d="M101 98Q122 81 143 97Q160 109 147 128Q134 147 108 160L88 175Q93 163 94 149Q83 116 101 98Z"/>
<path fill="#f9b480" d="M101 106Q116 91 130 97Q114 98 106 119Q102 132 97 133Q90 121 101 106Z"/>
<path fill="none" stroke="#a9654f" stroke-width="3" d="m126 120 13 3m-32 12 9 4m-17 8 7 3"/>
<g fill="#fff4d6" stroke="#b68c62" stroke-width="1.5"><path d="M76 86q-14 1-12-8q1-8 10-3q-4-12 5-13q8-1 7 10q10-8 15-1q5 7-7 12q10 5 4 11q-5 6-14-3q-1 12-9 9q-8-3 1-14Z"/><circle cx="82" cy="81" r="5" fill="#e6ad51"/></g>
"""
const SUMMER := """
<path d="M44 128Q67 115 91 127T143 127T207 117L202 142Q178 167 132 174Q80 162 48 143Z" fill="#87bdb5"/>
<path d="M46 142q21-11 40-3t39 0t42-1t33-3M59 152q18-5 30-2m63 2q18-5 29-5" stroke="#edf5db" stroke-width="3" fill="none"/>
<path fill="#78a16e" stroke="#56795d" stroke-width="2.4" d="M64 115Q78 93 108 102L93 110L108 112Q91 124 64 115ZM164 116Q179 95 202 107L187 113L195 117Q176 124 164 116Z"/>
<path fill="#cf7f75" stroke="#955d56" stroke-width="3" d="M111 108Q97 92 107 74Q121 79 131 94Q126 75 137 57Q152 72 150 91Q160 76 176 77Q177 96 151 110Q133 122 111 108Z"/>
<path fill="#f4c2a9" stroke="#ad726a" stroke-width="2" d="M111 102Q110 87 116 84Q130 90 135 104Q138 86 147 80Q154 96 145 107Q157 97 166 98Q162 110 143 115Q121 118 111 102Z"/>
<g fill="#edc876" stroke="#93734f" stroke-width="2"><path d="M83 143Q103 118 123 133Q127 122 136 119Q132 130 137 135Q130 139 123 137Q102 154 83 143Z"/><circle cx="92" cy="140" r="1.5" fill="#544d45"/></g>
<g fill="none" stroke="#577e66" stroke-width="2.5"><path d="M58 122q6-21 4-35m2 17q5-16 13-24m112 44q5-12 4-28"/><path d="m61 90-1-13m15 4 5-10" stroke="#a98258" stroke-width="4"/></g>
"""
const AUTUMN := """
<path fill="#e8b46b" d="M40 137Q63 117 93 124Q126 138 153 123Q186 109 216 124L198 160Q156 189 103 180Z"/>
<path d="M55 149q43-15 79 0m-32 8q49-12 87-16" stroke="#bf8952" stroke-width="2" fill="none"/>
<g stroke="#92613f" stroke-width="3" fill="none"><path d="M115 170q-1-52-25-95M123 167q-1-69 12-113M126 166q20-56 50-81"/></g>
<g fill="#e9b650" stroke="#916c41" stroke-width="2"><path d="M101 103Q79 106 79 88Q94 89 101 103ZM102 105Q97 87 104 82Q116 95 105 112ZM94 91Q77 89 78 73Q93 76 94 91ZM91 81Q86 70 89 60Q104 74 94 89Z"/>
<path d="M126 106Q104 99 111 84Q125 87 126 106ZM127 106Q130 87 146 85Q146 100 127 109ZM128 89Q111 79 118 66Q132 72 128 89ZM131 83Q136 65 148 62Q151 76 131 85ZM133 69Q124 55 137 42Q145 56 133 69Z"/>
<path d="M148 115Q145 96 153 90Q166 102 148 119ZM151 116Q161 98 177 102Q173 118 151 118ZM162 101Q159 86 167 78Q179 92 162 104ZM166 96Q178 81 188 84Q186 97 166 99Z"/></g>
<path d="M107 149q12 8 30 3l-3 9q-14 4-28-3Z" fill="#b35f51" stroke="#794b40" stroke-width="2.5"/>
<path d="M129 156q14-15 24-10q8 8-12 11q11 6 14 17q-16-3-25-15Z" fill="#cb7460" stroke="#825246" stroke-width="2"/>
"""
const FOREST := """
<path fill="#658574" d="M41 150q24-44 41-25q14-37 39-11q15-31 35-7q23-31 51 27l-15 35q-75 43-150-19Z"/>
<path fill="#f5d79a" d="M107 53q-27-1-28 24q0 17 14 23q-29-1-31-25q0-27 31-29Z"/>
<path d="M105 98q0-26 20-26q18 0 18 25" fill="none" stroke="#d5b783" stroke-width="5"/>
<path d="M96 102l12-11h36l14 13l-7 9l-6 29l-16 11l-18-7l-8-31Z" fill="#d8ac75" stroke="#524f49" stroke-width="3.5"/>
<path d="M106 109l42 1l-8 26l-13 6l-13-5Z" fill="#ffe8a0" stroke="#956d4b" stroke-width="2"/>
<path d="m126 110 1 31m-21-39h47m-42 44 26 4m-11 4v10" fill="none" stroke="#8c654a" stroke-width="3"/>
<g fill="#ffe7a0"><circle cx="65" cy="115" r="2.8"/><circle cx="80" cy="135" r="3.5"/><circle cx="173" cy="79" r="3.5"/><circle cx="184" cy="111" r="3"/><circle cx="156" cy="56" r="2"/></g>
<path d="M169 142q-10-20-16-13q-5 9 12 15q-12 1-9 7q6 5 13-7q4 12 11 6q5-8-8-8q12-4 8-10q-6-6-11 10Z" fill="#e3c895" stroke="#636955" stroke-width="2"/>
"""
const SNOW := """
<path d="M44 135l39-48l14 17l21-33l37 44l15-19l39 36l-15 28q-75 39-150-25Z" fill="#91a9b2"/>
<path d="m68 106 15-19 14 17 21-33 17 21-11-6-6 7-6-4-13 23-9-7-5 5-5-9Z" fill="#f4f4df"/>
<path d="M45 143q35-20 67-3t93-5l-17 26q-63 32-142-18Z" fill="#f7f4dc"/>
<path d="M128 158v-36" stroke="#826a53" stroke-width="9"/>
<path d="m130 63-21 34 9-1-27 30 14-2-19 22q23 9 44-1q18 9 41-1l-21-21 13 2-25-30 11 3Z" fill="#517e77" stroke="#536c61" stroke-width="3.5" stroke-linejoin="round"/>
<path d="m129 65-12 22 8-2 6 5 6-4 3 3Zm-15 47q10 4 15-2q8 6 15 4l8 9q-14-2-22-6q-10 8-23 5Z" fill="#edf2db"/>
<path d="m129 42 4 10 11 0-8 7 3 10-10-6-8 6 2-10-8-7 10-1Z" fill="#f1c46c" stroke="#9c815b" stroke-width="2"/>
<g fill="#fcf6de"><circle cx="69" cy="72" r="3"/><circle cx="90" cy="58" r="2"/><circle cx="169" cy="70" r="3"/><circle cx="184" cy="97" r="2"/></g>
"""
const ANCIENT := """
<path fill="#89a184" d="M48 142q28-25 51-17q33-25 65-7q16-14 37 8l-5 33q-78 42-148-17Z"/>
<path fill="#bcbe92" stroke="#647765" stroke-width="3" d="M76 146l8-45h19l-6 44Zm79-1-4-48h17l9 49Zm-83-47 17-15 64-9 26 11-4 11-75 6Z"/>
<path fill="#d7d1a0" stroke="#71816b" stroke-width="3" d="m70 84 29-16 54-7 29 14-5 10-75 7Zm2 65 103-5 14 10-2 8-117 2-10-6Z"/>
<path d="M84 91q9-19 25-23q18-5 19-16m-12 11q13-2 20-12" fill="none" stroke="#718853" stroke-width="3"/>
<path d="M127 69q-10-17 3-25q8 13-3 25Zm-18-1q-12 0-15-10q13-1 15 10Z" fill="#74915b"/>
<g transform="rotate(27 135 137)" stroke="#816e49" stroke-width="3"><path fill="#dfc581" d="M119 128a13 13 0 1 1 14 13l-2 21h-9v-5h-5v-6h6l1-13q-4-2-5-10Z"/><circle cx="132" cy="126" r="5" fill="#92a68a"/></g>
"""
const TROPHY := """
<g fill="none" stroke-linecap="round"><path d="M83 87q-31-15-27 12q5 27 43 31m75-43q31-15 27 12q-5 27-43 31" stroke="#8a643e" stroke-width="10"/><path d="M83 87q-31-15-27 12q5 27 43 31m75-43q31-15 27 12q-5 27-43 31" stroke="#f2d38e" stroke-width="5"/></g>
<path d="M82 83q4 43 32 54l7 5v13l-17 5-4 9h59l-4-9-17-5v-13l7-6q27-15 31-53Z" fill="#ddb360" stroke="#8a633c" stroke-width="4"/>
<path d="M88 87q4 31 23 41q-13-16-14-40Z" fill="#fff0b6"/>
<path d="M79 81q51-13 101 0v7q-53 9-101 0Z" fill="#f3d68a" stroke="#9b744a" stroke-width="2.8"/>
<g stroke="#627347" stroke-width="2"><path d="M126 108q-10-13-3-18q9 4 10 14q6-13 15-11q-2 10-14 16Z" fill="#81a05f"/><path d="M122 108q10-8 16 0q5 9-16 20q-5-14 0-20Z" fill="#d78358"/></g>
<path d="M92 68q-8-16-20-12q1 10 20 12Zm66-3q13-18 24-11q-4 9-24 11Z" fill="#779358"/>
<path d="m129 34 4 11 13 1-10 7 3 13-11-7-11 7 3-12-10-8 13-1Z" fill="#ffe398" stroke="#b78d50" stroke-width="2.5"/>
"""
const MOTIFS := {"spring":SPRING,"summer":SUMMER,"autumn":AUTUMN,"forest":FOREST,"snow":SNOW,"ancient":ANCIENT,"graduation":TROPHY}
static var _cache: Dictionary = {}

static func svg(key:String) -> String:
	if not PALETTES.has(key): return ""
	var c:Array=PALETTES[key]
	var shape:String=SHAPES[key]
	var defs:='<defs><linearGradient id="rim" x2=".75" y2="1"><stop stop-color="#fff0bf"/><stop offset=".32" stop-color="#%s"/><stop offset=".60" stop-color="#b78d55"/><stop offset=".84" stop-color="#f4d594"/><stop offset="1" stop-color="#9e794c"/></linearGradient><linearGradient id="sky" x1=".08" y1="0" x2=".82" y2="1"><stop stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient></defs>'%[c[1],c[2],c[3]]
	var cloth:='<path fill="#%s" stroke="#%s" stroke-width="4" d="m71 174-8 59 29-9 16 19 15-44m13-1 15 43 18-18 24 9-9-60Z"/><g stroke="#f7daaa" stroke-width="1.5" stroke-dasharray="3 4" fill="none"><path d="m77 183-7 41 23-7 12 15 9-30m28-1 11 28 15-15 17 7-7-40"/></g>'%[c[4],c[0]]
	var bezel:='<path transform="translate(0 4)" fill="#634e3b" opacity=".35" d="%s"/><path d="%s" stroke="#%s" stroke-width="4" fill="url(#rim)"/><path d="%s" transform="translate(12.8 11) scale(.90)" fill="url(#sky)" stroke="#%s" stroke-width="3"/><path d="%s" transform="translate(18.6 16.6) scale(.855)" fill="none" stroke="#fff4cb" opacity=".85" stroke-width="1.75" stroke-dasharray="2 4"/>'%[shape,shape,c[0],shape,c[0],shape]
	var branch:='<g fill="#%s" stroke="#%s" stroke-width="1.5"><path d="M67 156q8 18 41 32q-18-13-21-23q-6 5-1 13q-14-9-19-22Z"/><path d="M77 172q-20 1-20-9q13-2 20 9Zm14 8q-15 7-22 0q8-5 22 0Zm12 7q-11 7-19 3q5-7 19-3Z"/></g>'%[c[1],c[0]]
	var garnish:=branch+'<g transform="translate(256 0) scale(-1 1)">'+branch+'</g><circle cx="128" cy="187" r="4" fill="#ffe9ac" stroke="#967952" stroke-width="1.6"/>'
	return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">'+defs+cloth+bezel+str(MOTIFS[key])+garnish+'</svg>'

static func texture(key:String) -> Texture2D:
	if _cache.has(key): return _cache[key]
	var master:=svg(key)
	if master.is_empty(): return null
	var image:=Image.new()
	if image.load_svg_from_string(master,2.0)!=OK: return null
	image.generate_mipmaps()
	var result:=ImageTexture.create_from_image(image)
	_cache[key]=result
	return result
