// Merge 05-asset-specs/_parts/*.csv into asset-list.csv and asset-list.md.
// Usage: node src/merge-assets.js <kit root>
const fs = require('fs'), path = require('path');
const root = process.argv[2];
const partsDir = path.join(root, '05-asset-specs', '_parts');

function parse(text) {
  const rows = []; let row = [], cell = '', q = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (q) {
      if (c === '"' && text[i + 1] === '"') { cell += '"'; i++; }
      else if (c === '"') q = false;
      else cell += c;
    } else if (c === '"') q = true;
    else if (c === ',') { row.push(cell); cell = ''; }
    else if (c === '\n' || c === '\r') {
      if (c === '\r' && text[i + 1] === '\n') i++;
      row.push(cell); cell = '';
      if (row.some(v => v.trim())) rows.push(row);
      row = [];
    } else cell += c;
  }
  row.push(cell);
  if (row.some(v => v.trim())) rows.push(row);
  return rows;
}
const esc = v => /[",\n]/.test(v) ? '"' + v.replace(/"/g, '""') + '"' : v;

const HEADER = ['id', 'module', 'name_cn', 'kind', 'size_1x', 'transparent', 'slicing', 'screens', 'priority', 'pipeline', 'notes'];
const all = [], seen = new Map();
for (const f of fs.readdirSync(partsDir).filter(f => f.endsWith('.csv')).sort()) {
  const [head, ...rows] = parse(fs.readFileSync(path.join(partsDir, f), 'utf8').replace(/^﻿/, ''));
  const idx = HEADER.map(h => head.map(x => x.trim().toLowerCase()).indexOf(h));
  for (const r of rows) {
    const rec = idx.map(i => (i >= 0 ? (r[i] || '') : '').trim());
    if (!rec[0]) continue;
    if (seen.has(rec[0])) { console.warn(`duplicate ${rec[0]} in ${f} (kept the one from ${seen.get(rec[0])})`); continue; }
    seen.set(rec[0], f);
    all.push(rec);
  }
}
const order = id => { const m = id.match(/^P-([A-Z]+)-(\d+)/); return m ? [m[1], Number(m[2])] : [id, 0]; };
all.sort((a, b) => { const [ma, na] = order(a[0]), [mb, nb] = order(b[0]); return ma === mb ? na - nb : ma.localeCompare(mb); });

const outDir = path.join(root, '05-asset-specs');
fs.writeFileSync(path.join(outDir, 'asset-list.csv'), '﻿' + [HEADER, ...all].map(r => r.map(esc).join(',')).join('\r\n') + '\r\n');

const byPrio = p => all.filter(r => r[8] === p).length;
const md = [
  '# 素材规格表',
  '',
  `共 ${all.length} 项：P0 ${byPrio('P0')} · P1 ${byPrio('P1')} · P2 ${byPrio('P2')}。`,
  '',
  '- 同一份数据也在 `asset-list.csv` 里，可以用 Excel 打开。',
  '- 每项的出图提示词在 `prompts/` 下对应模块的文件里，按 id 查找。',
  '- **P0：** 先做，决定观感的大图和角色。',
  '- **P1：** 第二批。',
  '- **P2：** 可选升级。',
  '- **pipeline 含义：**',
  '  - ImageGen+key：出图后抠图',
  '  - ImageGen：整张背景',
  '  - HTML-render：已由本包渲染',
  '  - code：交给代码绘制',
  '',
];
let mod = null;
for (const r of all) {
  const m = order(r[0])[0];
  if (m !== mod) {
    mod = m;
    md.push('', `## ${m}`, '', '| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |', '|---|---|---|---|---|---|---|---|---|');
  }
  md.push(`| ${r[0]} | ${r[2]} | ${r[3]} | ${r[4]} | ${r[5]} | ${r[6]} | ${r[7].replace(/\|/g, '/')} | ${r[8]} | ${r[9]} |`);
}
fs.writeFileSync(path.join(outDir, 'asset-list.md'), md.join('\n') + '\n');
console.log('assets', all.length, 'P0', byPrio('P0'), 'P1', byPrio('P1'), 'P2', byPrio('P2'));
