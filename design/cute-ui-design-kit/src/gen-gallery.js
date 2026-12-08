// Build 04-screens/index.html: every screen mockup grouped by folder, thumbnail links to its HTML source.
// Usage: node src/gen-gallery.js <kit root>
const fs = require('fs'), path = require('path');
const root = process.argv[2];
const dir = path.join(root, '04-screens');
const GROUPS = [['main', '主线 · 守住萝卜田'], ['garden', '萝卜小院 · 管理中心 · 商店'], ['pet', '桌边团子兔 · 桌宠与打字'], ['arcade', '萝卜游乐园 · 小游戏']];
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
let sections = '', total = 0;
for (const [g, label] of GROUPS) {
  const gd = path.join(dir, g);
  if (!fs.existsSync(gd)) continue;
  const pages = fs.readdirSync(gd).filter(f => f.endsWith('.html')).sort();
  const cells = pages.map(f => {
    const html = fs.readFileSync(path.join(gd, f), 'utf8');
    const title = (html.match(/<title>([^<]*)<\/title>/) || [, f])[1];
    const png = f.replace(/\.html$/, '.png');
    const img = fs.existsSync(path.join(gd, png)) ? `<img src="${g}/${png}" loading="lazy">` : '<div class="missing">no png</div>';
    total++;
    return `<a class="cell card" href="${g}/${f}">${img}<b>${esc(title)}</b><code>${g}/${f}</code></a>`;
  }).join('\n');
  sections += `<section><div class="sec">${esc(label)} <span class="pill muted">${pages.length}</span></div><div class="grid">${cells}</div></section>\n`;
}
// v2: 07-art modules (Godot-ready art packs). One card per module: its sheet / preview PNG + README.
const ART_NAMES = { lobby: '萝卜游乐园大厅 · 田园游园会', garden: '萝卜小院 · 小岛与道具', marble: '连珠小径（祖玛）', pinball: '花园弹珠台', breakout: '弹球消砖 · 田园弹球', bubble: '泡泡龙 · 田园泡泡龙', seed: '接种子 · 丰收果园' };
const artDir = path.join(root, '07-art');
if (fs.existsSync(artDir)) {
  const mods = fs.readdirSync(artDir).filter(m => fs.statSync(path.join(artDir, m)).isDirectory()).sort();
  const cells = mods.map(m => {
    const md = path.join(artDir, m);
    const pngs = fs.readdirSync(md).filter(x => x.endsWith('.png')).sort((p, q) => (q.includes('sheet') - p.includes('sheet')));
    const pic = pngs[0] ? `<img src="../07-art/${m}/${pngs[0]}" loading="lazy">` : '<div class="missing">见 README</div>';
    const readme = fs.existsSync(path.join(md, 'README.md')) ? `../07-art/${m}/README.md` : `../07-art/${m}/`;
    return `<a class="cell card" href="${readme}">${pic}<b>${esc(ART_NAMES[m] || m)}</b><code>07-art/${m}/</code></a>`;
  }).join('\n');
  sections += `<section><div class="sec">v2 素材包 07-art（可直接导入 Godot 的切图 + manifest + README） <span class="pill muted">${mods.length}</span></div><div class="grid">${cells}</div></section>\n`;
}
const page = `<!DOCTYPE html>
<html lang="zh-CN"><head><meta charset="utf-8"><title>守住萝卜田 · 界面稿索引 · v2 萌芽版</title>
<link rel="stylesheet" href="../src/kit.css">
<style>
  body { background: #efe6d2; }
  .sheet { width: 1600px; padding: 32px 36px 44px; background: var(--grain), linear-gradient(180deg,#f4ecd9,#efe4cc); display: flex; flex-direction: column; gap: 26px; }
  .head { display: flex; align-items: flex-end; gap: 18px; }
  .head .sub { color: var(--ink-muted); font-size: 14px; padding-bottom: 6px; }
  section { display: flex; flex-direction: column; gap: 12px; }
  .grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 16px; }
  .cell { display: flex; flex-direction: column; gap: 6px; padding: 10px 10px 12px; color: var(--ink); text-decoration: none; }
  .cell img { width: 100%; height: 200px; object-fit: contain; background: #e7dcc4; border-radius: 9px; border: 1.5px solid var(--line); }
  .cell b { font-size: 13.5px; } .cell code { font: 500 11px/1 Consolas, monospace; color: var(--ink-muted); }
  .missing { height: 200px; display: grid; place-items: center; color: var(--ink-faint); background: #f1e9db; border-radius: 9px; }
</style></head>
<body><div class="sheet">
<div class="head"><span class="plaque wood">界面稿索引</span><span class="sub">${total} 张界面稿。点击缩略图打开 HTML 源稿（浏览器直接打开即可，需联网加载 Google Fonts）；同名 PNG 是 2x/3x 渲染图。标有「ART P-xxx」的区域是待出图位置，规格见 05-asset-specs。</span></div>
${sections}</div></body></html>
`;
fs.writeFileSync(path.join(dir, 'index.html'), page);
console.log('gallery screens', total);
