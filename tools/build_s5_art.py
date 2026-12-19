"""Original native SVG art and synthesized PCM audio for the S5 plan. No audit refresh."""
import hashlib,json,math,random,struct,wave
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
INK='#795247';CREAM='#fff4dc';GREEN='#a3bb7c';BLUE='#a7cbd6';ORANGE='#e7ad72'
def svg(w,h,body):return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><g stroke="{INK}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">{body}</g></svg>\n'
def path(d,fill='none',stroke=None,width=None):return f'<path d="{d}" fill="{fill}"'+(f' stroke="{stroke}"' if stroke else '')+(f' stroke-width="{width}"' if width else '')+'/>'
def circle(x,y,r,fill):return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}"/>'
def rect(x,y,w,h,fill,rx=6):return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}"/>'
def leaf(x=32,y=32,color=GREEN):return f'<g transform="translate({x} {y})">'+path('M-18 11 Q-20-17 20-19 Q21 15-18 11',color)+path('M-15 10 L11-11')+'</g>'
def book():return path('M8 10 Q21 5 32 12 Q44 5 56 10 L56 50 Q44 44 32 51 Q19 44 8 50 Z',CREAM)+path('M32 12 L32 51 M14 20 L25 23 M39 23 L50 20')
def radish():return path('M19 25 Q9 44 31 56 Q52 43 43 25 Z',CREAM)+leaf(29,19)+path('M29 50 L32 60')
def basket(hurt=False):
 b=path('M12 27 L20 55 Q32 61 47 54 L54 27 Z','#d8ad79')+path('M17 27 Q18 8 33 8 Q48 9 49 27 M17 37 L51 37 M19 46 L48 46 M26 29 L27 54 M38 29 L38 55')
 b=leaf(25,18)+circle(42,24,9,ORANGE)+b
 if hurt:b+=path('M34 29 L28 39 L36 43 L31 53','none','#a1634f',3)
 return b
def shield():return path('M13 10 L32 5 L51 10 L49 34 Q45 48 32 58 Q18 48 15 34 Z',BLUE)+path('M22 31 L29 38 L43 22', 'none',CREAM,5)
def wave_mark():return path('M6 42 Q11 22 25 32 Q29 10 44 17 Q52 22 43 31 Q54 29 59 40 Q47 57 32 48 Q17 57 6 42',BLUE)+path('M15 41 Q25 46 31 37 M35 24 Q43 20 44 25', 'none',CREAM,3)
def flower():
 b=''
 for angle in range(0,360,60):b+=f'<ellipse cx="32" cy="19" rx="8" ry="14" fill="{ORANGE}" transform="rotate({angle} 32 32)"/>'
 return b+circle(32,32,9,'#efd398')
def icon(id):
 if id.endswith('tool_bomb'):return path('M12 16 Q22 5 40 14 Q57 19 49 36 Q35 51 15 45 Q8 31 12 16',GREEN)+circle(23,27,6,'#d4dba1')+circle(38,31,6,'#d4dba1')+path('M44 11 L50 5 M51 18 L59 17 M47 43 L53 51')
 if id.endswith('tool_decoy'):return '<g stroke="#654736" stroke-width="2.1" stroke-linejoin="round" stroke-linecap="round">\n<path fill="#719984" d="M12 60l2-11q3-8 12-9l9 1q9 5 10 18-13 4-33 1z"/>\n<path fill="#b5b893" d="M18 48l3-5 4 2-3 7zM34 44l4-2 3 9-4 2z" stroke-width="1.3"/>\n<path fill="#db7053" d="M13 42q12 4 23-1l1 6-6 3-3 9-5-8-6 3 2-8z"/>\n<path fill="#f2d0a1" d="M8 27q1-16 21-16 14 1 17 14 6 21-13 22C16 49 5 42 8 27z"/>\n<path fill="#d7a25b" d="M7 29 4 34l4-1-3 6 7-4m28-13 6 2-1 7-4-3" stroke-width="1.5"/>\n<path fill="#719d8a" d="m9 33 7-2 2 7-7 2z" stroke-width="1.1"/>\n<path fill="none" d="m10 32-1-2m5 1 0-2m2 8 2 0m-7 2 0 2" stroke-width="1.1"/>\n<path fill="#f08c71" d="M17 38q4-3 8-1 0 4-6 4zm20-3q4-3 7-1-1 4-6 4z" stroke="none"/>\n<g fill="#533e31" stroke="none"><ellipse cx="24.8" cy="31.8" rx="2.45" ry="3.15"/><ellipse cx="38.2" cy="29.9" rx="2.05" ry="2.85"/></g>\n<path fill="none" d="M26 39q5 3 9-3"/>\n<path fill="#efc277" d="M8 24q2-14 12-19 9-5 17 3l7 11-3 4-25 5z"/>\n<path fill="#658b7c" d="M10 18q16-8 30-7l3 6q-18 0-31 9z"/>\n<path fill="#f2ca83" d="M4 26q16-12 36-13 8 0 11 5 1 3-9 6-9 4-19 3l-11 4q-9 2-10-1-1-2 2-4z"/>\n<path fill="none" stroke="#b6844c" stroke-width="1.3" d="m10 27 8-4m15-5 7-1M21 10l4-3"/>\n<path fill="#fff2d6" d="M13 19q-5-2-3-5 2-3 5 0 1-5 4-3 3 2-1 5 5-1 5 2-1 3-6 2-3 5-5 2z" stroke-width="1.2"/>\n<circle cx="15.8" cy="17.5" r="1.8" fill="#edb04e" stroke-width="1"/>\n<path fill="#b47747" d="M42 32q1-3 4-1l4 8 7-10q1-2 4 0 2 2 0 4l-8 11 1 12q0 6-4 6-3 0-3-4l1-14-5-9z"/>\n<path fill="none" stroke="#be604b" stroke-width="2.8" d="m44.4 33-12 10 26.2-12"/>\n<path fill="#edd299" d="M41 52q5-2 8-5 4-3 6 0 2 1 1 4-2 4-8 6-4 1-7-2z" stroke-width="1.6"/>\n<path fill="#efce8a" d="M24 46q0-4 4-4 1-4 4-3 5 1 4 6-3 6-7 6-3-1-5-5z" stroke-width="1.7"/>\n</g>'
 if id.endswith('tool_hedge'):return path('M8 51 L8 29 Q11 18 20 23 Q21 5 32 14 Q47 8 48 25 Q60 23 56 51 Z',GREEN)+path('M14 43 L51 43 M24 51 L24 33 M40 51 L40 30')
 if 'deepseek_fan' in id:return wave_mark()+path('M17 19 L8 8 M32 13 L32 3 M48 16 L57 5')
 if 'deepseek_pool' in id:return '<ellipse cx="32" cy="44" rx="27" ry="12" fill="'+BLUE+'"/>'+circle(24,24,8,'#e6f4ed')+circle(43,16,5,'#e6f4ed')
 if 'claude_fold' in id:return book()+f'<g transform="translate(24 15) scale(.48)">{shield()}</g>'
 if 'claude_trap' in id:return path('M6 43 L21 23 L35 39 L51 17 L57 48 Z',CREAM)+leaf(32,24)+path('M13 54 L49 54')
 if 'tidal_power' in id:return wave_mark()+path('M20 40 Q14 12 46 7 Q49 35 20 40',GREEN)+path('M20 40 L40 15')
 if 'tidal_push' in id:return wave_mark()+path('M32 14 L14 14 L22 6 M14 14 L22 22', 'none',INK,4)
 if 'paper_range' in id:return book()+path('M3 4 L16 4 M3 4 L3 17 M61 4 L48 4 M61 4 L61 17')
 if 'paper_shield' in id:return shield()+leaf(32,30,'#eee0ab')
 if 'harvest_guard' in id:return radish()+path('M7 40 Q3 17 15 9 M49 55 Q63 40 57 19', 'none',ORANGE,4)
 if 'last_basket' in id:return basket()+f'<g transform="translate(32 23) scale(.5)">{shield()}</g>'
 if 'leaf_roll' in id:return path('M11 23 Q17 12 39 15 Q55 24 49 40 Q39 55 19 46 Q8 37 11 23',GREEN)+path('M14 23 L44 41 M20 17 L49 32 M14 34 L36 48', 'none','#dce6ab',4)
 if 'root_bun' in id:return path('M9 42 Q8 24 31 16 Q54 24 55 42 Q33 58 9 42',CREAM)+path('M20 29 L27 23 M29 32 L34 24 M37 33 L41 28')+leaf(33,12)
 if 'bean_cookie' in id:return circle(32,34,24,'#e5c48d')+circle(23,26,5,GREEN)+circle(41,32,5,GREEN)+circle(28,44,5,GREEN)
 if 'garden_plate' in id:return '<ellipse cx="32" cy="39" rx="28" ry="19" fill="'+CREAM+'"/>'+leaf(20,28)+circle(40,32,8,ORANGE)+circle(32,44,6,GREEN)+path('M45 45 L53 49')
 if id.endswith('snack'):return path('M10 31 L20 14 L43 14 L55 31 L43 51 L20 51 Z','#efcf8f')+circle(26,27,2,INK)+circle(40,35,2,INK)+circle(28,43,2,INK)
 if id.endswith('ball'):return circle(32,32,26,'#e4bd92')+path('M8 23 Q31 8 45 12 L31 34 L9 44 Z',BLUE)+path('M31 34 L53 48 M31 34 L29 58', 'none',CREAM,4)
 if id.endswith('pea'):return circle(32,35,21,GREEN)+path('M19 34 Q25 23 31 23 M36 43 Q43 44 46 35', 'none','#e3edc3',4)
 if id.endswith('affection'):return path('M32 54 Q2 36 10 18 Q20 7 32 22 Q45 7 55 19 Q62 37 32 54','#e6a598')
 if id.endswith('sleep'):return path('M43 8 Q22 12 23 31 Q25 49 47 48 Q37 60 23 52 Q2 43 10 23 Q19 4 43 8','#eed6a0')+circle(49,21,3,BLUE)
 if id.endswith('goal_slot'):return rect(6,9,52,49,CREAM)+path('M18 3 L18 16 M46 3 L46 16')+leaf()
 if id.endswith('wish_done'):return circle(32,32,26,'#c4d6a7')+path('M17 32 L27 43 L48 20','none',INK,5)
 if id.endswith('inventory_full'):return rect(8,21,48,35,'#dbb587')+path('M8 21 L18 10 L48 10 L56 21 M32 22 L32 56')+circle(49,15,12,'#ecd494')+path('M49 7 L49 16 M49 21 L49 22','none',INK,3)
 if 'hanging_deepseek' in id:return path('M32 4 L32 17')+wave_mark()+path('M23 48 L18 61 M41 48 L47 61')
 if 'hanging_claude' in id:return path('M32 3 L32 15')+flower()+path('M22 46 L17 61 M42 46 L47 61')
 if id.endswith('mode_main'):return path('M7 55 L7 18 L21 9 L33 18 L48 9 L58 18 L58 55 Z','#d8ba8f')+leaf(32,35)
 if id.endswith('mode_garden'):return path('M5 29 L32 7 L59 29 M12 27 L12 57 L51 57 L51 27',CREAM)+leaf(32,39)
 if id.endswith('mode_pet'):return path('M12 52 Q4 29 16 13 Q21 5 28 18 Q42 5 49 18 Q62 35 50 52 Z',CREAM)+circle(24,34,3,INK)+circle(42,34,3,INK)+path('M29 43 Q33 47 38 43')
 if id.endswith('route_preview'):return path('M8 54 L8 38 L29 38 L29 11 L53 11', 'none',ORANGE,10)+path('M46 3 L57 11 L46 20')
 if id.endswith('relocate'):return path('M7 32 L56 32 M7 32 L19 20 M7 32 L19 44 M56 32 L44 20 M56 32 L44 44','none',INK,5)+circle(32,32,7,GREEN)
 if id.endswith('meal_menu'):return '<ellipse cx="32" cy="38" rx="26" ry="16" fill="'+CREAM+'"/>'+path('M14 27 Q23 14 44 22 L48 34 Q29 46 14 34 Z',GREEN)+path('M14 10 L14 24 M22 8 L22 21 M47 7 L47 21')
 if id.endswith('play_menu'):return circle(23,27,17,BLUE)+circle(44,44,15,'#e9b58d')+path('M21 13 L21 41 M7 27 L38 27 M33 44 L55 44')
 if id.endswith('goal_flag'):return path('M14 59 L14 7 M15 8 Q34 1 54 13 L47 34 Q29 24 15 31',GREEN)
 raise ValueError('Unimplemented native icon '+id)
def native(item):
 id=item['id'];w,h=item['canvas']
 if 'backdrop' in id:
  palette=['#eef0cc','#e0e9c8','#efdfba'];color=palette[['yard','bamboo','storehouse'].index(id.split('_')[-1])]
  b=rect(0,0,w,h,color,25)+path('M14 510 Q180 481 300 509 T606 510 T945 500', '#d0c594')
  for x in range(22,960,82):b+=path(f'M{x} 39 L{x} 12 M{x-12} 23 L{x+51} 23', 'none','#b5a47e',7)
  for i in range(30):
   x=20+(i*193)%920;y=18+(i*47)%35 if i%2 else 505+(i*7)%20
   b+=f'<g transform="translate({x} {y}) scale(.55)">{leaf(0,0,"#a7bd81")}</g>'
  if 'bamboo' in id:
   for x in [16,939]:b+=path(f'M{x} 70 L{x+3} 460 M{x-5} 150 L{x+8} 150 M{x-5} 280 L{x+8} 280','none','#a3b27d',10)
  return svg(w,h,b)
 if '_road_' in id:
  shape=id.split('_')[-1];color={'yard':'#e3cba2','bamboo':'#d5c399','storehouse':'#e3ba8c'}[id.split('_')[2]]
  d={'straight':'M64-8 L64 136','corner':'M64-8 L64 64 L136 64','tee':'M-8 64 L136 64 M64-8 L64 64','cross':'M-8 64 L136 64 M64-8 L64 136','entry':'M-8 64 L136 64','exit':'M-8 64 L136 64'}[shape]
  b=path(d,'none','#b29472',92)+path(d,'none',color,84)+path(d,'none','#eddbb6',60)
  if shape=='entry':b+=path('M32 51 L50 64 L32 77', 'none','#b29472',5)
  if shape=='exit':b+=path('M91 41 L91 87', 'none','#b29472',5)
  return svg(w,h,b)
 if '_card_' in id:
  kind=id.split('_')[-1];colors={'common':'#f4ebdb','uncommon':'#cbdfea','rare':'#ddd1ed','epic':'#ecd494','form':'#d8e2bd'}
  b=rect(2,2,w-4,h-4,colors[kind],20)+rect(11,11,w-22,h-22,'none',14)+rect(23,60,w-46,151,CREAM,14)
  for x in [25,w-25]:b+=f'<g transform="translate({x} 29) scale(.3)">{leaf(0,0)}</g>'
  b+=path(f'M32 232 L{w-32} 232', 'none','#ad937a',2)
  return svg(w,h,b)
 if '_theme_' in id:
  blue='deepseek' in id;c1='#d5e9e6' if blue else '#f1dec3';c2='#a7c6ce' if blue else '#d7b178'
  b=path('M18 164 Q8 121 56 102 L96 75 L129 31 L425 31 L454 104 Q484 126 464 193 Q402 252 292 234 Q174 261 41 217 Z',c1)+path('M23 174 Q160 221 284 211 Q391 231 466 169 L464 193 Q402 252 292 234 Q174 261 41 217 Z',c2)
  for x in [57,114,374,425]:b+=f'<g transform="translate({x} 94) scale(.55)">{wave_mark() if blue else flower()}</g>'
  return svg(w,h,b)
 if '/terrain/' in item['target']:
  if id.endswith('wetland'):b='<ellipse cx="64" cy="77" rx="54" ry="32" fill="#b0d2ce"/>'+path('M22 72 Q44 61 64 72 T110 71 M29 88 Q54 79 82 89','none','#e6f1d9',5)
  elif id.endswith('highground'):b=path('M13 77 L31 38 L94 35 L116 75 L99 104 L31 108 Z','#b8b99a')+path('M13 77 L39 87 L99 84 L116 75 M39 87 L31 108')+leaf(65,56)
  elif id.endswith('fertile'):b=rect(12,35,104,71,'#b28e68',17)+path('M23 57 L105 57 M23 77 L105 77 M23 95 L105 95','none','#dfb786',4)+leaf(64,34)
  elif id.endswith('bridge'):b=path('M9 35 L120 35 L120 99 L9 99 Z','#d9ad7b')+''.join(path(f'M{x} 35 L{x} 99') for x in range(18,120,18))+path('M9 28 L120 28 M9 107 L120 107','none',INK,7)
  else:
   opened=id.endswith('open');b=path('M20 104 L20 28 M107 104 L107 28','none','#bd9471',10)+path('M20 38 L64 17' if opened else 'M20 44 L106 44','none','#d9b17c',10)+circle(107,44,8,GREEN if opened else ORANGE)
  return svg(w,h,b)
 if '/objectives/' in item['target'] and not id.endswith('goal_flag'):
  b=basket('hurt' in id)
  if 'cart' in id:b+=path('M5 45 L58 45 L62 35 M12 47 L8 55')+circle(18,58,6,'#b18b67')+circle(47,58,6,'#b18b67')
  if 'broken' in id:b+=path('M26 28 L32 39 L24 46','none','#af7056',3)
  return svg(w,h,f'<g transform="scale(2)">{b}</g>')
 if id.endswith('cooking_board'):return svg(w,h,rect(5,8,118,80,'#d7ae80',14)+rect(14,16,99,60,'#f0d6a8',12)+f'<g transform="translate(10 14) scale(.8)">{leaf()}</g>'+f'<g transform="translate(58 19) scale(.8)">{radish()}</g>')
 if id.endswith('cook_pot'):return svg(w,h,path('M17 40 L80 40 L74 77 Q46 91 23 77 Z','#c6c6a6')+path('M16 44 L7 43 L7 58 L20 60 M80 44 L90 43 L90 58 L77 60 M23 30 Q47 13 74 30 Z',CREAM)+path('M52 19 L52 12 M31 13 Q24 6 31 1 M69 13 Q62 6 69 1')+leaf(47,53))
 return svg(w,h,f'<g transform="scale({w/64} {h/64})">{icon(id)}</g>')
def main():
 plan=json.loads((ROOT/'design/garden-guard/s5_asset_plan.json').read_text('utf8'));log=[]
 for item in plan['new_images']:
  if item['method']=='imagegen':continue
  p=ROOT/'game'/item['target'][6:];p.parent.mkdir(parents=True,exist_ok=True);content=native(item)
  if p.exists() and p.read_text('utf8')!=content:raise RuntimeError('Refuse silently overwrite original art '+str(p))
  p.write_text(content,'utf8');log.append({'id':item['id'],'source':'tools/build_s5_art.py','method':'original hand-authored SVG geometry','sha256':hashlib.sha256(p.read_bytes()).hexdigest()})
 audio=[]
 for index,item in enumerate(plan['new_audio']):
  p=ROOT/'game'/item['target'][6:];p.parent.mkdir(parents=True,exist_ok=True)
  sr=44100;duration=.26+.035*(index%5);rng=random.Random(5300+index);samples=[];freq=290+index*41
  for n in range(round(sr*duration)):
   t=n/sr;u=t/duration;env=(1-math.exp(-t*160))*max(0,1-u)**2
   tone=math.sin(2*math.pi*(freq*t+55*t*t))+0.27*math.sin(2*math.pi*freq*1.5*t)
   air=rng.uniform(-1,1)*(.20 if index in [0,1,3,4,5] else .04)
   samples.append(int(7200*env*(tone+air)))
  with wave.open(str(p),'wb') as out:out.setnchannels(1);out.setsampwidth(2);out.setframerate(sr);out.writeframes(struct.pack('<'+'h'*len(samples),*samples))
  audio.append({'id':item['id'],'target':item['target'],'source':'original deterministic synthesis tools/build_s5_art.py','sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'peak':max(abs(x) for x in samples)/32768,'seconds':duration,'listening_review':'not claimed'})
 dest=ROOT/'research/garden-guard/s5';dest.mkdir(parents=True,exist_ok=True)
 (dest/'native_art.json').write_text(json.dumps(log,ensure_ascii=False,indent=2)+'\n','utf8');(dest/'synth_audio.json').write_text(json.dumps(audio,ensure_ascii=False,indent=2)+'\n','utf8')
 print(f'Created {len(log)} original SVG and {len(audio)} original PCM clips. No audit files updated.')
if __name__=='__main__':main()
