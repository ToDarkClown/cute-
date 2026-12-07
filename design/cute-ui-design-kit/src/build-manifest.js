// Turn manifest.raw.json (from render.js elements) into the Godot-facing ui-kit-manifest.json.
// All margins are listed at @1x; multiply by the scale for @2x/@3x textures.
const fs = require('fs'), path = require('path');
const dir = process.argv[2];
const raw = JSON.parse(fs.readFileSync(path.join(dir, 'manifest.raw.json'), 'utf8'));
const nums = s => s ? s.split(',').map(Number) : null;
const ltrb = a => a && { left: a[0], top: a[1], right: a[2], bottom: a[3] };
const out = {
  about: 'UI kit textures for 守住萝卜田. Files: png/@1x, @2x, @3x/<name>.png. All margins below are in @1x pixels; multiply by the scale you load.',
  godot: {
    texture_margin: 'StyleBoxTexture.texture_margin_* (or NinePatchRect.patch_margin_*) = slice',
    expand_margin: 'StyleBoxTexture.expand_margin_* = pad, so the visible box matches the Control rect and the shadow spills outside',
    content_margin: 'StyleBoxTexture.content_margin_* = content',
    axis_stretch: 'stretch = tile -> AXIS_STRETCH_MODE_TILE_FIT on both axes (grain stays crisp); stretch -> AXIS_STRETCH_MODE_STRETCH',
    fixed: 'Entries without slice are fixed-size icons/knobs: use TextureRect, TextureButton or theme icons.',
  },
  items: {},
};
for (const [name, m] of Object.entries(raw)) {
  const [vw, vh] = nums(m.visible);
  out.items[name] = {
    file: `${name}.png`,
    size_1x: { w: m.w, h: m.h },
    visible_1x: { w: vw, h: vh },
    pad: ltrb(nums(m.pad)),
    slice: ltrb(nums(m.slice)),
    content: ltrb(nums(m.content)),
    stretch: m.stretch || (m.slice ? 'stretch' : 'fixed'),
    note: m.note,
  };
}
fs.writeFileSync(path.join(dir, '..', 'ui-kit-manifest.json'), JSON.stringify(out, null, 2));
fs.unlinkSync(path.join(dir, 'manifest.raw.json'));
console.log('items', Object.keys(out.items).length);
