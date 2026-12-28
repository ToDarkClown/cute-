const fs=require('fs');const {O,Art,leaf,flower,radish,tuft,tiles}=require('./lib.js');
const out=(n,a)=>fs.writeFileSync(`svg/${n}.svg`,a.svg());
const PAL=['#ef9474','#e98768','#f3a07f','#e58062'];
function gate(hover){const a=new Art(264,236);
 const post=a.lin([[0,'#e9b880'],[.45,'#d79a60'],[1,'#b27445']],0,0,1,0);
 for(const x of [48,216]){a.add(`<ellipse cx="${x+4}" cy="226" rx="24" ry="6" fill="#4b3a1c" fill-opacity=".22"/>`);
  a.add(`<path d="M${x-11} 56L${x-12} 220Q${x} 229 ${x+12} 220L${x+11} 56Z" fill="${post}" stroke="${O}" stroke-width="4" stroke-linejoin="round"/>`);
  a.add(`<g stroke="#9a6238" stroke-width="2.2" stroke-linecap="round" fill="none" stroke-opacity=".75"><path d="M${x-4} 140Q${x-6} 156 ${x-3} 172"/><path d="M${x+5} 176Q${x+3} 190 ${x+5} 204"/><ellipse cx="${x+3}" cy="154" rx="3" ry="5"/></g><path d="M${x-7} 132L${x-7.5} 212" stroke="#ffe3b5" stroke-opacity=".6" stroke-width="3" stroke-linecap="round"/>`)}
 // braces under the roof
 for(const [x,d] of [[59,1],[205,-1]])a.add(`<path d="M${x} 164Q${x+d*4} 146 ${x+d*24} 140" fill="none" stroke="${O}" stroke-width="12" stroke-linecap="round"/><path d="M${x} 164Q${x+d*4} 146 ${x+d*24} 140" fill="none" stroke="#cf925a" stroke-width="5" stroke-linecap="round"/>`);
 // roof
 const roof='<path d="M50 16Q132 8 214 16Q226 40 256 60Q258 70 246 70Q132 58 18 70Q6 70 8 60Q38 40 50 16Z"/>';
 a.add(`<g fill="#e98768">${roof}</g>`);a.add(tiles(a,roof,8,256,28,4,14,13,PAL));
 const shade=a.lin([[0,'#fff0d8',.34],[.5,'#fff0d8',0],[1,'#7a2f1f',.26]]);a.add(`<g fill="${shade}" stroke="${O}" stroke-width="4.4" stroke-linejoin="round">${roof}</g>`);
 const ridge=a.lin([[0,'#f0c48c'],[1,'#c4854f']]);a.add(`<path d="M46 10Q132 1 218 10Q224 16 217 21Q132 12 47 21Q40 16 46 10Z" fill="${ridge}" stroke="${O}" stroke-width="4" stroke-linejoin="round"/>`);
 // ropes
 for(const x of [70,194])a.add(`<path d="M${x} 62L${x} 80" stroke="${O}" stroke-width="8" stroke-linecap="round"/><path d="M${x} 62L${x} 80" stroke="#f1d9a4" stroke-width="3.6" stroke-dasharray="4 2.4"/>`);
 // board
 const rim=a.lin(hover?[[0,'#ffd998'],[1,'#d99a55']]:[[0,'#eeb87a'],[1,'#c07f4a']]);const face=a.lin(hover?[[0,'#fffdf2'],[1,'#fff0c8']]:[[0,'#fffaec'],[1,'#fbe7c1']]);
 a.add(`<path d="M34 76Q132 68 230 76Q243 78 242 90L241 124Q241 136 229 137Q132 144 35 137Q23 136 23 124L22 90Q21 78 34 76Z" fill="#8a5432" stroke="${O}" stroke-width="4.4" transform="translate(0 5)"/>`);
 a.add(`<path d="M34 74Q132 66 230 74Q243 76 242 88L241 122Q241 133 229 134Q132 141 35 134Q23 133 23 122L22 88Q21 76 34 74Z" fill="${rim}" stroke="${O}" stroke-width="4.4" stroke-linejoin="round"/>`);
 a.add(`<path d="M41 81Q132 74 223 81Q234 82 234 91L233 118Q233 127 223 128Q132 134 41 128Q31 127 31 118L30 91Q30 82 41 81Z" fill="${face}" stroke="#a96c3e" stroke-width="2.6"/>`);

 a.add(`<path d="M64 128Q132 133 200 128" fill="none" stroke="#e9c48e" stroke-width="2" stroke-linecap="round"/>`);
 // vine over the right shoulder
 a.add(`<path d="M250 64C240 76 246 92 236 106C230 118 222 126 220 150C218 170 226 182 214 204" fill="none" stroke="${O}" stroke-width="6.4" stroke-linecap="round"/><path d="M250 64C240 76 246 92 236 106C230 118 222 126 220 150C218 170 226 182 214 204" fill="none" stroke="#7fae58" stroke-width="3" stroke-linecap="round"/>`);
 for(const [x,y,s,r,t] of [[248,70,.85,60,0],[238,88,.8,-70,1],[240,102,.9,70,2],[226,124,.85,-75,0],[222,146,.9,70,1],[220,166,.8,-70,2],[221,186,.85,75,0]])a.add(leaf(a,x,y,s,r,t));
 a.add(flower(a,238,122,1.25,'#ffb7c0'));a.add(flower(a,247,82,.95,'#fff6ea','#ffcf5e',20));a.add(flower(a,214,158,.95,'#fff6ea','#ffcf5e',30));a.add(flower(a,226,196,.9,'#ffb7c0'));
 // left shoulder sprig + mascot
 for(const [x,y,s,r,t] of [[20,70,.9,-50,1],[28,66,.85,10,0],[20,82,.7,-95,2]])a.add(leaf(a,x,y,s,r,t));
 a.add(radish(a,32,110,1.06,-8));
 a.add(tuft(a,40,226,.8));a.add(tuft(a,222,226,.85));a.add(flower(a,64,219,.8,'#fff6ea'));a.add(flower(a,200,221,.75,'#ffd98a','#e8964d'));return a}
out('sign',gate(false));out('sign_hover',gate(true));
function cottage(){const a=new Art(216,196);
 a.add(`<ellipse cx="110" cy="186" rx="92" ry="9" fill="#4b3a1c" fill-opacity=".2"/>`);
 // chimney
 const ch=a.lin([[0,'#f3dcc0'],[1,'#d2a987']],0,0,1,0);a.add(`<path d="M146 20L170 20L170 66L146 66Z" fill="${ch}" stroke="${O}" stroke-width="4" stroke-linejoin="round"/><g stroke="#a97b5c" stroke-width="2" stroke-opacity=".7"><path d="M148 34L168 34M148 48L168 48M158 34L158 48"/></g><rect x="141" y="12" width="34" height="11" rx="4" fill="#d98a68" stroke="${O}" stroke-width="4"/>`);
 // wall
 const wall=a.lin([[0,'#f2dcb4'],[.25,'#fff5dd'],[1,'#fbe6bf']]);a.add(`<path d="M36 98L180 98L178 182Q108 188 38 182Z" fill="${wall}" stroke="${O}" stroke-width="4.4" stroke-linejoin="round"/>`);
 const c=a.clip('<path d="M36 98L180 98L178 182Q108 188 38 182Z"/>');a.add(`<g clip-path="${c}"><rect x="30" y="98" width="156" height="17" fill="#8a5432" fill-opacity=".22"/>${[0,1,2,3,4,5,6,7,8].map(i=>`<ellipse cx="${40+i*17}" cy="${180+(i%2)}" rx="10" ry="8" fill="${['#cfc4b2','#ddd3c1','#bfb39f'][i%3]}" stroke="${O}" stroke-width="2.4"/>`).join('')}</g>`);
 for(const x of [40,176])a.add(`<path d="M${x-4} 104L${x-4} 178" stroke="${O}" stroke-width="2.4"/>`);
 // door
 const door=a.lin([[0,'#a9cf83'],[1,'#6c9f56']],0,0,1,1);a.add(`<path d="M86 184L86 140Q86 116 108 116Q130 116 130 140L130 184Z" fill="#c98a55" stroke="${O}" stroke-width="4"/><path d="M92 184L92 141Q92 122 108 122Q124 122 124 141L124 184Z" fill="${door}" stroke="${O}" stroke-width="2.8"/><path d="M100 186L100 126M116 186L116 126" stroke="#4f7f3f" stroke-opacity=".45" stroke-width="2"/><path d="M108 146C101 140 101 133 105 133C107 133 108 135 108 136C108 135 109 133 111 133C115 133 115 140 108 146Z" fill="#fff3cf" stroke="${O}" stroke-width="2"/><circle cx="119" cy="158" r="3" fill="#ffd76a" stroke="${O}" stroke-width="1.8"/>`);
 a.add(`<path d="M80 183Q108 178 136 183L139 191Q108 196 77 191Z" fill="#e0d5c2" stroke="${O}" stroke-width="3.4" stroke-linejoin="round"/>`);
 // windows
 const glass=a.lin([[0,'#fff1b8'],[1,'#ffd68a']]);
 for(const x of [48,140])a.add(`<rect x="${x}" y="126" width="28" height="30" rx="8" fill="#c98a55" stroke="${O}" stroke-width="3.6"/><rect x="${x+5}" y="131" width="18" height="20" rx="4" fill="${glass}" stroke="${O}" stroke-width="2"/><path d="M${x+14} 131L${x+14} 151M${x+5} 141L${x+23} 141" stroke="#a96c3e" stroke-width="2.4"/><path d="M${x+8} 137L${x+11} 134" stroke="#fff" stroke-width="2.2" stroke-linecap="round"/><path d="M${x-4} 156L${x+32} 156L${x+29} 167L${x-1} 167Z" fill="#b9763f" stroke="${O}" stroke-width="3" stroke-linejoin="round"/>`+leaf(a,x+3,157,.5,-20,0)+leaf(a,x+25,157,.5,20,1)+flower(a,x+7,154,.62,'#ffb7c0')+flower(a,x+21,154,.62,'#fff6ea')+flower(a,x+14,152,.62,'#ffd98a','#e8964d'));
 // roof
 const roof='<path d="M60 36Q108 28 156 36Q172 72 206 98Q210 110 196 111Q108 98 20 111Q6 110 10 98Q44 72 60 36Z"/>';a.add(`<g fill="#e98768">${roof}</g>`);a.add(tiles(a,roof,10,206,48,5,17,14,PAL));
 const sh=a.lin([[0,'#fff0d8',.34],[.55,'#fff0d8',0],[1,'#7a2f1f',.28]]);a.add(`<g fill="${sh}" stroke="${O}" stroke-width="4.6" stroke-linejoin="round">${roof}</g>`);
 const ridge=a.lin([[0,'#f0c48c'],[1,'#c4854f']]);a.add(`<path d="M56 29Q108 20 160 29Q167 36 159 42Q108 33 57 42Q49 36 56 29Z" fill="${ridge}" stroke="${O}" stroke-width="4" stroke-linejoin="round"/>`);
 // dormer with the radish crest
 a.add(`<path d="M80 102Q82 76 108 58Q134 76 136 102Q108 96 80 102Z" fill="#c98a55" stroke="${O}" stroke-width="4.2" stroke-linejoin="round"/><path d="M88 96Q91 80 108 68Q125 80 128 96Q108 92 88 96Z" fill="#fff5dd" stroke="${O}" stroke-width="2.6"/>`);a.add(radish(a,108,87,.42,0,false));
 // ivy
 for(const [x,y,s,r,t] of [[34,112,.9,-60,0],[40,122,.8,40,1],[32,130,.8,-70,2],[40,142,.8,50,0],[34,152,.75,-60,1],[182,112,.85,60,1],[176,122,.75,-40,2]])a.add(leaf(a,x,y,s,r,t));
 a.add(flower(a,33,120,.75,'#ffb7c0'));a.add(tuft(a,30,190,.78));a.add(tuft(a,188,190,.78));a.add(flower(a,52,186,.75,'#fff6ea'));a.add(flower(a,168,187,.75,'#ffb7c0'));return a}
out('cottage',cottage());
function mailbox(){const a=new Art(56,84);const p=a.lin([[0,'#e0a76c'],[1,'#b27445']],0,0,1,0);const b=a.lin([[0,'#ffb39b'],[1,'#e2745c']]);
 a.add(`<ellipse cx="29" cy="78" rx="16" ry="4" fill="#4b3a1c" fill-opacity=".22"/><path d="M23 40L23 76Q28 80 33 76L33 40Z" fill="${p}" stroke="${O}" stroke-width="3.6"/><path d="M8 42L8 26Q8 10 24 10L36 10Q50 10 50 26L50 42Z" fill="${b}" stroke="${O}" stroke-width="4" stroke-linejoin="round"/><path d="M8 42L8 26Q8 12 19 12Q30 12 30 26L30 42Z" fill="#fff5dd" stroke="${O}" stroke-width="3"/><path d="M19 32C13 27 13 21 16.5 21C18 21 19 22.5 19 23.5C19 22.5 20 21 21.5 21C25 21 25 27 19 32Z" fill="#f58d9b" stroke="${O}" stroke-width="1.8"/><path d="M42 26L42 6L53 6L53 13L42 13" fill="#ffd76a" stroke="${O}" stroke-width="2.8" stroke-linejoin="round"/>`);a.add(tuft(a,28,80,.62));return a}
out('mailbox',mailbox());
// Picket fence following the back shore. Canvas region (140,40)-(460,120) in logical units.
function fence(){const anchors=[[26,166],[28,122],[58,94],[100,80],[144,86],[188,70],[238,62],[288,66],[334,60],[386,66],[428,78],[456,102],[462,142],[458,184],[442,222],[406,250],[356,264],[296,270],[228,272],[160,270],[96,260],[48,238],[26,204]];
 const pts=[];const n=anchors.length;for(let i=3;i<12;i++){const g=k=>anchors[(k+n)%n];const [p0,p1,p2,p3]=[g(i-1),g(i),g(i+1),g(i+2)];for(let s=0;s<40;s++){const t=s/40,t2=t*t,t3=t2*t;pts.push([0,1].map(d=>.5*(2*p1[d]+(p2[d]-p0[d])*t+(2*p0[d]-5*p1[d]+4*p2[d]-p3[d])*t2+(3*p1[d]-p0[d]-3*p2[d]+p3[d])*t3)))}}
 const at=x=>{let b=pts[0];for(const p of pts)if(p[1]<112&&Math.abs(p[0]-x)<Math.abs(b[0]-x))b=p;return b[1]+12};
 const a=new Art(640,160);const X=x=>(x-140)*2,Y=y=>(y-40)*2;const g=a.lin([[0,'#fffdf4'],[1,'#ecd9b6']]);const xs=[];for(let x=162;x<=446;x+=11.4)xs.push(x);
 for(const dy of [-12,-5]){const d=xs.map((x,i)=>`${i?'L':'M'}${X(x)} ${Y(at(x)+dy)}`).join('');a.add(`<path d="${d}" fill="none" stroke="${O}" stroke-width="8.4" stroke-linecap="round" stroke-linejoin="round"/><path d="${d}" fill="none" stroke="#f6e6c6" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>`)}
 for(const x of xs){const cx=X(x),b=Y(at(x)),t=b-36;a.add(`<path d="M${cx-6.5} ${b}L${cx-6.5} ${t+8}Q${cx-6} ${t+3} ${cx} ${t-1}Q${cx+6} ${t+3} ${cx+6.5} ${t+8}L${cx+6.5} ${b}Z" fill="${g}" stroke="${O}" stroke-width="3.2" stroke-linejoin="round"/>`)}
 return a}
out('back_fence',fence());
function round(state){const a=new Art(80,84);const dy=state==='pressed'?4:0;const rim=a.lin(state==='hover'?[[0,'#ffdc9f'],[1,'#dd9f5c']]:[[0,'#f3c083'],[1,'#c8884f']]);const face=a.rad(state==='hover'?[[0,'#ffffff'],[1,'#fff0c4']]:state==='pressed'?[[0,'#fbeccb'],[1,'#efd6a2']]:[[0,'#fffdf4'],[1,'#fbe9c6']],.4,.3,.8);
 a.add(`<ellipse cx="40" cy="${72}" rx="27" ry="7" fill="#4b3a1c" fill-opacity=".25"/><circle cx="40" cy="44" r="33" fill="#8a5432" stroke="${O}" stroke-width="3.6"/><circle cx="40" cy="${38+dy}" r="33" fill="${rim}" stroke="${O}" stroke-width="3.6"/><circle cx="40" cy="${38+dy}" r="25.5" fill="${face}" stroke="#a96c3e" stroke-width="2.4"/><path d="M14 ${32+dy}Q18 ${15+dy} 34 ${10+dy}" stroke="#fff4d8" stroke-width="3" stroke-opacity=".85" fill="none" stroke-linecap="round"/>`);
 a.add(leaf(a,62,14+dy,.62,48,0));a.add(leaf(a,60,15+dy,.55,-8,2));return a}
for(const s of ['normal','hover','pressed'])out('btn_round_garden_'+s,round(s));
// Name-tag chips: 2x nine-slice, coloured disc under the icon.
function chip(kind,state){const a=new Art(160,66);const dy=state==='pressed'?3:0;const disc=kind==='visitor'?['#ffc4c4','#ef8f98']:['#c4e39a','#7fb35f'];const face=a.lin(state==='hover'?[[0,'#ffffff'],[1,'#fff1cb']]:state==='pressed'?[[0,'#f9e7c2'],[1,'#f3dbac']]:[[0,'#fffcf1'],[1,'#fcebc9']]);const d=a.lin([[0,disc[0]],[1,disc[1]]]);
 a.add(`<rect x="8" y="14" width="144" height="46" rx="23" fill="#4b3a1c" fill-opacity=".16"/><rect x="6" y="9" width="148" height="45" rx="22.5" fill="#b9794a" stroke="${O}" stroke-width="3.4"/><rect x="6" y="${4+dy}" width="148" height="45" rx="22.5" fill="${face}" stroke="${O}" stroke-width="3.4"/><path d="M54 ${10+dy}L132 ${10+dy}" stroke="#fff" stroke-width="2.6" stroke-linecap="round" stroke-opacity=".9"/><circle cx="30" cy="${26.5+dy}" r="18" fill="${d}" stroke="${O}" stroke-width="2.4"/><path d="M18.5 ${22+dy}Q21 ${14+dy} 29 ${13+dy}" stroke="#fff" stroke-opacity=".6" stroke-width="2.4" fill="none" stroke-linecap="round"/>`);return a}
for(const k of ['garden','visitor'])for(const s of ['normal','hover','pressed'])out(`chip_${k}_${s}`,chip(k,s));
