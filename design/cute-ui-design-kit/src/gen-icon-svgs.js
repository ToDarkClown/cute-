// Write every icon as a standalone SVG (colour and mono) for Godot's SVG importer.
const fs = require('fs'), path = require('path');
const { svg, names } = require('./icons.js');
const out = process.argv[2];
fs.mkdirSync(path.join(out, 'color'), { recursive: true });
fs.mkdirSync(path.join(out, 'mono'), { recursive: true });
for (const n of names) {
  fs.writeFileSync(path.join(out, 'color', n + '.svg'), svg(n) + '\n');
  fs.writeFileSync(path.join(out, 'mono', n + '.svg'), svg(n, { mono: true }).replace(/currentColor/g, '#ffffff') + '\n');
}
console.log('svg icons', names.length);
