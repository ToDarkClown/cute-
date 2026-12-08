// Merge one or more manifest.raw.json files (from `render.js elements`) into a Godot-facing
// manifest.json for a 07-art module. Same field names as 02-ui-kit/ui-kit-manifest.json.
// Usage: node src/build-art-manifest.js <out manifest.json> "<about text>" <raw.json>[:scales] ...
//   e.g. node src/build-art-manifest.js 07-art/lobby/manifest.json "大厅素材" parts.raw.json:1,2,3 bg.raw.json:1,2
const fs = require('fs');
const [out, about, ...raws] = process.argv.slice(2);
const nums = s => s ? String(s).split(',').map(Number) : null;
const ltrb = a => a && { left: a[0], top: a[1], right: a[2], bottom: a[3] };
const doc = {
  about,
  files: 'png/@1x、@2x、@3x/<name>.png（背景类只有 @1x、@2x）。下面所有数值都是 @1x 像素；加载 @2x/@3x 时乘以倍率。',
  godot: {
    texture_margin: 'StyleBoxTexture.texture_margin_* 或 NinePatchRect.patch_margin_* = slice（已含 pad）',
    expand_margin: 'StyleBoxTexture.expand_margin_* = pad：可见框与 Control 等大，阴影/光晕溢出到外面',
    content_margin: 'StyleBoxTexture.content_margin_* = content（相对可见框）',
    axis_stretch: 'stretch → AXIS_STRETCH_MODE_STRETCH；tile → 两个方向 TILE_FIT；tile-x → 横向 TILE_FIT、纵向 STRETCH；fixed → TextureRect / draw_texture 原尺寸',
    place: 'place = 推荐放置坐标（父节点坐标系，@1x，指可见框左上角，不含 pad）',
  },
  items: {},
};
for (const spec of raws) {
  const [file, sc] = spec.split(':');
  const raw = JSON.parse(fs.readFileSync(file, 'utf8'));
  for (const [name, m] of Object.entries(raw)) {
    const [vw, vh] = nums(m.visible) || [m.w, m.h];
    const item = {
      file: `${name}.png`,
      scales: sc ? sc.split(',').map(s => `@${s}x`) : ['@1x', '@2x', '@3x'],
      size_1x: { w: m.w, h: m.h },
      visible_1x: { w: vw, h: vh },
      pad: ltrb(nums(m.pad)),
      slice: ltrb(nums(m.slice)),
      content: ltrb(nums(m.content)),
      stretch: m.stretch || (m.slice ? 'stretch' : 'fixed'),
      note: m.note,
    };
    for (const [k, v] of Object.entries(m)) if (!(k in item) && !['name', 'w', 'h', 'visible'].includes(k) && v != null) item[k] = /^-?[\d.]+(,-?[\d.]+)+$/.test(v) ? nums(v) : v;
    doc.items[name] = item;
  }
}
fs.writeFileSync(out, JSON.stringify(doc, null, 2));
console.log('items', Object.keys(doc.items).length, '->', out);
