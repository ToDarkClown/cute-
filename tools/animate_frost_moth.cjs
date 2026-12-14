// Frost moth: offline in-plane wing rig for both looks, not a gameplay clock.
// Node >= 22.15. Example: node tools/animate_frost_moth.cjs tmp/moth --proof
// Coordinates below reference the approved monster_masters.png at its native resolution.
// The renderer has no third-party dependencies and writes only to a new staging directory.
"use strict";
const fs = require("node:fs"), path = require("node:path"), zlib = require("node:zlib");
const {createHash} = require("node:crypto");
const hash = bytes => createHash("sha256").update(bytes).digest("hex");

// The registered original is an 8-bit truecolor (sRGB), non-interlaced PNG.
// No native packages or chroma-key utility are needed for these two cells.
function readMaster(bytes) {
    const w = bytes.readUInt32BE(16), h = bytes.readUInt32BE(20);
    if (w !== 1774 || h !== 887 || bytes[24] !== 8 || bytes[25] !== 2 || bytes[28]) throw Error("Unexpected master format");
    const chunks = [];
    for (let i=8; i<bytes.length;) {
        const n = bytes.readUInt32BE(i);
        if (bytes.toString("ascii",i+4,i+8)==="IDAT") chunks.push(bytes.subarray(i+8,i+8+n));
        i += 12+n;
    }
    const raw = zlib.inflateSync(Buffer.concat(chunks)), out = Buffer.alloc(w*h*3);
    let j=0, k=0;
    for (let y=0; y<h; y++) {
        const filter=raw[j++];
        for (let x=0; x<w*3; x++) {
            const a=x>=3?out[k-3]:0, b=y?out[k-w*3]:0, c=x>=3&&y?out[k-w*3-3]:0;
            const l=Math.abs(b-c), u=Math.abs(a-c), d=Math.abs(a+b-2*c);
            const paeth=l<=u && l<=d?a:u<=d?b:c;
            out[k++] = raw[j++] + (filter===4?paeth:filter===3?(a+b)>>1:filter===2?b:filter===1?a:0);
        }
    }
    return {w,h,out};
}

function encode(w,h,rgba) {
    const chunk=(name,bytes)=>{
        const b=Buffer.alloc(bytes.length+12);
        b.writeUInt32BE(bytes.length); b.write(name,4); bytes.copy(b,8);
        b.writeUInt32BE(zlib.crc32(b.subarray(4,-4)),b.length-4);
        return b;
    };
    const header=Buffer.alloc(13);
    header.writeUInt32BE(w); header.writeUInt32BE(h,4); header[8]=8; header[9]=6;
    const raw=Buffer.alloc(h*(w*4+1));
    for (let y=0; y<h; y++) {
        const i=y*w*4, j=i+y;
        raw[j]=1; // Sub filter
        for (let x=0; x<w*4; x++) raw[j+x+1]=rgba[i+x]-(x<4?0:rgba[i+x-4]);
    }
    return Buffer.concat([Buffer.from("89504e470d0a1a0a","hex"), chunk("IHDR",header),chunk("IDAT",zlib.deflateSync(raw,{level:9})),chunk("IEND",Buffer.alloc(0))]);
}

const master=fs.readFileSync(path.resolve(__dirname,"../research/garden-guard/battle_support/monster_masters.png"));
if (hash(master)!=="ef126b62ae83a378d81c78adff0b595fc6004e9bd340f30b3866be88ce16ed3c") throw Error("Master changed; review wing seams");
const source=readMaster(master), N=192, COLUMNS=8, FRAMES=42, TAU=Math.PI*2;
const target=process.argv[2];
if (!target || target.startsWith("-") || fs.existsSync(target)) throw Error("Pass an unused staging directory");
fs.mkdirSync(target,{recursive:true});
const clamp=x=>Math.max(0,Math.min(1,x));
const seam=(v,points)=>{
    for(let i=2; i<points.length; i+=2)
        if(v<=points[i]) return points[i-1]+(points[i+1]-points[i-1])*clamp((v-points[i-2])/(points[i]-points[i-2]));
    return points[points.length-1];
};

// Y at the leading edge of the near wing, feather vein and tip of the shorter wing.
const edge=[1480,237,1496,219,1515,198,1538,178,1562,161,1593,148,1625,137,1662,132,1676,132,1697,137,1729,153];
const vein=[1480,254,1545,260,1573,258,1600,259,1617,261,1642,270,1668,282,1695,302,1729,310];
const tail=[1510,270,1540,291,1550,303,1567,321,1584,335,1602,346,1629,357,1657,364,1681,370,1730,390];
// X at the right contour of the head/ruff. Exclude the little lens of sky by the antennae.
const bib=[95,1574,120,1550,135,1530,140,1525,146,1516,152,1507,165,1489,175,1472,183,1478,190,1480,
    202,1491,214,1498,222,1499,224,1518,229,1522,232,1526,238,1536,242,1536,244,1532,251,1544,
    262,1547,264,1544,270,1548,278,1550,284,1550,287,1544,291,1541,298,1542,306,1538,312,1530,
    313,1520,317,1521,326,1517,333,1513,330,1500,337,1497,344,1487,349,1479,345,1470,356,1457];
const PITCH=450, X0=1310, Y0=12;
function plate(){return new Uint8ClampedArray(PITCH*425*4)}
function plates(pearl) {
    const crown=plate(), abdomen=plate(), far=plate(), fore=plate(), hind=plate();
    function color(dst,i,x,y,light=1,shadow=0){
        const k=((Math.round(y)+(pearl?442:0))*source.w+Math.round(x))*3,
            r=source.out[k],g=source.out[k+1],b=source.out[k+2];
        // Render from the original, *before* thumbnailing; remove magenta spill at the outer ink.
        const fringe=clamp((Math.min(r,b)-g-43)/155);
        if(fringe>=1)return;
        // Only despill dark edge ink, not the lilac fur or blue highlights.
        const spill=clamp((72-g)/33)*clamp((r-g-8)/34)*Math.max(0,b-g+5);
        dst[i]=Math.max(r-.66*spill-27*fringe,55*fringe)*light*(1-shadow)+48*shadow;
        dst[i+1]=g*light*(1-shadow)+43*shadow;
        dst[i+2]=Math.max(b-spill-90*fringe,0)*light*(1-shadow)+72*shadow;
        dst[i+3]=255*(1-fringe);
    }
    for(let y=57;y<=405;y++) for(let x=1341;x<1732;x++) {
        const i=4*((y-Y0)*PITCH+x-X0), head=seam(y,bib), lead=seam(x,edge),
            split=seam(x,vein), rear=seam(x,tail);
        if (y<355 && x<=head) color(crown,i,x,y);
        if ((y>=290 && (x<=1540 || (y>=rear && (x<1638 || y>378)))) || (x<=head && y>273))
            color(abdomen,i,x,y);
        // Reveal a little more blue fur when the fan lifts. Follow the hidden round
        // abdomen under the wing rather than dragging pixels off the ends of the feet.
        // Seal the hinge behind the bib and taper the abdomen into the folded
        // tail. Neither joint may expose the chroma plate during the upstroke.
        if (((x-1530)/30)**2+((y-271)/33)**2<=1) color(abdomen,i,1558,340,.68);
        const rim=1-((x-1546-.62*(y-321))/83)**2-((y-321)/49)**2;
        if(x>=1518 && y>=274 && y<rear+18 && rim>=0) {
            const t=clamp((y-rear-4)/14)*clamp((1-rim)*6)*(abdomen[i+3]/255);
            const r=abdomen[i],g=abdomen[i+1],b=abdomen[i+2];
            color(abdomen,i,1548+11*Math.sin(.061*(x-1555)+.029*(y-325)),Math.max(326,339+(y-322)*.35-.16*Math.max(0,x-1560)),
                .72+.31*clamp(rim*1.15)-.17*clamp((x-1546)/42),clamp((.105-rim)*10));
            abdomen[i]+=t*(r-abdomen[i]); abdomen[i+1]+=t*(g-abdomen[i+1]); abdomen[i+2]+=t*(b-abdomen[i+2]);
        }
        // Only the back blade is behind the antennae, body and feet. Its exposed
        // upper outline is painted in the master; the underside hides the joint.
        if(x>head && y>=95 && x>=1470 && x<1677) {
            const upper=seam(x,[1470,197,1494,169,1512,151,1538,132,1563,118,1590,108,1613,102,1634,101,1656,105,1668,114,1674,121,1677,132]);
            const lower=seam(x,[1470,257,1510,264,1580,236,1630,214,1660,188,1670,169,1675,145,1677,132]);
            // Do not duplicate the near wing's leading ink line on the far wing.
            if(y<lower) {
                const tex=upper+5+Math.max(0,lead-upper-9)*clamp((y-upper-5)/Math.max(1,lower-upper-5));
                color(far,i,x,y<upper+5?y:tex,.92,clamp(Math.max(y-lower+4,x-1672)*.25));
            }
        }
        const curl=Math.min(split+3,seam(x,[1652,288,1673,289,1684,287,1694,282,1699,275,1700,263,1710,253,1728,245]));
        if(x>=1495 && y>=lead && y<curl && x>head) {
            color(fore,i,x,Math.min(y,split-1),1,clamp((y-curl+4)*.3));
            if(y<lead+3 && x<1671) color(fore,i,x,y,1,.5);
        }
        // Underlap the forewing with the shorter, independently flexed hindwing.
        // The painted flower and vein never stretch across the articulation seam.
        const overlap=clamp((1713-x)/34)*74;
        const arc=Math.max(split-overlap,seam(x,[1540,222,1590,205,1620,196,1655,199,1669,206,1682,216,1690,230,1693,248,1696,292,1702,312,1704,332,1728,402]));
        if(x>1536 && y>=arc && y<=rear+1 && x<=1704) {
            color(hind,i,x,y<split?split+Math.min(10,(split-y)*.26):y,1,clamp(Math.max(Math.min(.5,(split-y)*.011),(arc-y+4)*.22)));
            if(x<1547 && y<232) hind[i+3]=0;
        }
    }
    return {crown,abdomen,far,fore,hind};
}

// Local inverse projection of a hinged blade. span changes as it banks into
// depth; the springy tip trails the root. All layers remain under the bib.
function hinge(phase,which) {
    const short=which==="hind", back=which==="far";
    const t=phase-(short ? .43 : back ? -.24 : 0), s=Math.sin(t+.17*Math.sin(t+.65));
    const a=short ? .91-.09*s : back ? .825-.085*s : .921-.108*s;
    const b=short ? -.12*s : .06+.184*s;
    const c=short ? -.155-.423*s : back ? -.215-.31*s : -.119-.435*s;
    const d=short ? .84+.185*s : back ? .805+.108*s : .772+.2*s;
    const z=1/(a*d-b*c);
    return {au:d*z,av:-b*z,bu:-c*z,bv:a*z,flex:(short?19:14)*Math.cos(t),tone:1+s*.045};
}
function pose(index) {
    // Two subtly different strokes per 0.70 s loop; weight follows lift.
    const slow=index*TAU/FRAMES, phase=slow*2+.085*Math.sin(slow)-.12;
    return {fore:hinge(phase,"fore"), hind:hinge(phase,"hind"), far:hinge(phase,"far"),
        lift:10-5.1*Math.sin(phase+.56)-3.1*Math.sin(slow+.4),
        angle:.022*Math.sin(slow-.58)-.011*Math.cos(phase), tuck:4+2*Math.cos(phase-.3)};
}
function render(parts,index,out) {
    const p=pose(index);
    let rr=0,gg=0,bb=0,aa=0,free=1;
    function over(plane,x,y,tone) {
        const u=Math.round(x)-X0, v=Math.round(y)-Y0;
        if(u<0||u>=PITCH||v<0||v>=425)return;
        const i=(v*PITCH+u)*4, a=plane[i+3]/255;
        if(!a)return;
        const amount=free*a;
        rr+=amount*plane[i]*tone; gg+=amount*plane[i+1]*tone; bb+=amount*plane[i+2]*tone;
        aa+=amount; free-=amount;
    }
    function wing(plane,m,u,v) {
        const tip=m.au*u+m.av*v;
        v-=m.flex*Math.max(0,tip/210)**2;
        over(plane,1510+m.au*u+m.av*v,260+m.bu*u+m.bv*v,m.tone);
    }
    // 5x5 area sampling from the full-size master. Ground y=158 and pivot
    // x=96 mirror the other six actions; only the flapping character clears it.
    const samples=5;
    for(let y=9;y<164;y++) for(let x=15;x<180;x++) {
        rr=gg=bb=aa=0;
        for(let j=0;j<samples;j++) for(let k=0;k<samples;k++) {
            free=1;
            const sx=(x+(k+.5)/samples-95.5)*(388/139)+1537.5;
            const sy=(y+(j+.5)/samples-158)*(340/122)+402.5+p.lift;
            const u=sx-1510+p.angle*(sy-260), v=sy-260-p.angle*(sx-1510);
            const foot=clamp((v-70)/62);
            over(parts.crown,u+1510,v+260,1);
            if(free>0)wing(parts.fore,p.fore,u,v);
            if(free>0)wing(parts.hind,p.hind,u,v);
            if(free>0)over(parts.abdomen,u+1510-foot*p.tuck*.7,v+260+foot*p.tuck,1);
            if(free>0)wing(parts.far,p.far,u,v);
        }
        if(aa>0) {
            const i=4*(y*N+x);
            out[i]=Math.min(255,Math.round(rr/aa));out[i+1]=Math.min(255,Math.round(gg/aa));
            out[i+2]=Math.min(255,Math.round(bb/aa));out[i+3]=Math.round(255*aa/(samples*samples));
        }
    }
}
function place(sheet,width,tile,ox,oy){
    for(let y=0;y<N;y++)tile.copy(sheet,4*((oy+y)*width+ox),y*N*4,(y+1)*N*4);
}
const proof=process.argv.includes("--proof");
for(const pearl of [false,true]){
    const alias=pearl?"frost_moth_pearl_move":"frost_moth_move";
    const parts=plates(pearl), width=N*COLUMNS, height=N*Math.ceil(FRAMES/COLUMNS);
    const atlas=Buffer.alloc(4*width*height), tile=Buffer.alloc(4*N*N);
    for(let i=0;i<FRAMES;i++){
        tile.fill(0);render(parts,i,tile);
        place(atlas,width,tile,N*(i%COLUMNS),N*Math.floor(i/COLUMNS));
    }
    const png=encode(width,height,atlas);
    fs.writeFileSync(path.join(target,alias+".png"),png);
    console.log(alias,hash(png));
    if(proof) {
        const samples=[0,2,4,6,8,10,12,14,16,18,20,31], cols=4;
        const contact=Buffer.alloc(cols*N*3*N*4);
        for(const [i,k] of samples.entries()){
            for(let y=0;y<N;y++){
                const x=4*((Math.floor(k/8)*N+y)*width+(k%8)*N);
                atlas.copy(tile,y*N*4,x,x+N*4);
            }
            place(contact,cols*N,tile,N*(i%cols),N*Math.floor(i/cols));
        }
        fs.writeFileSync(path.join(target,alias+"_proof.png"),encode(cols*N,3*N,contact));
        const soil=[235,213,188];
        for(let k=0;k<contact.length;k+=4) {
            for(let c=0;c<3;c++)contact[k+c]=Math.round(soil[c]+(contact[k+c]-soil[c])*contact[k+3]/255);
            contact[k+3]=255;
        }
        fs.writeFileSync(path.join(target,alias+"_soil.png"),encode(cols*N,3*N,contact));
    }
}
