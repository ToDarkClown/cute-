// 守住萝卜田 icon set: 24-unit grid, 2px round warm-brown outline, one accent fill.
// ICONS[name] = [accentColour, innerSvg]; elements with class="acc" take the accent fill.
// Browser: <i data-i="coin"></i> (add data-mono for a single-colour icon that follows currentColor).
// Node: require('./icons.js').svg('coin', { size: 24 }).
(function (root) {
  const INK = '#4a3221', CREAM = '#fffcf4', LEAF = '#93b46a';

  function gear(cx, cy, ro, ri, n) {
    const pts = [];
    for (let i = 0; i < n; i++) {
      const a = (i * 360) / n;
      [[a - 17, ri], [a - 10, ro], [a + 10, ro], [a + 17, ri]].forEach(([d, r]) => {
        const t = (d - 90) * Math.PI / 180;
        pts.push((cx + r * Math.cos(t)).toFixed(2) + ' ' + (cy + r * Math.sin(t)).toFixed(2));
      });
    }
    return 'M' + pts.join('L') + 'Z';
  }
  function star(cx, cy, R, r, n = 5) {
    const pts = [];
    for (let i = 0; i < n * 2; i++) {
      const rad = i % 2 ? r : R, t = (i * 180 / n - 90) * Math.PI / 180;
      pts.push((cx + rad * Math.cos(t)).toFixed(2) + ' ' + (cy + rad * Math.sin(t)).toFixed(2));
    }
    return 'M' + pts.join('L') + 'Z';
  }
  const dot = (x, y) => `<circle cx="${x}" cy="${y}" r=".5"/>`;
  const speaker = '<path class="acc" d="M4 9.5h3.5L12 5.5v13l-4.5-4H4z"/>';

  const ICONS = {
    settings: ['#e2bd76', `<path class="acc" d="${gear(12, 12, 9.8, 7.2, 8)}"/><circle cx="12" cy="12" r="3" fill="${CREAM}"/>`],
    sound: ['#e2bd76', speaker + '<path d="M15.5 9a4 4 0 0 1 0 6M18 6.5a7.5 7.5 0 0 1 0 11"/>'],
    mute: ['#c98a86', speaker + '<path d="M16 9.5l5 5M21 9.5l-5 5"/>'],
    music: ['#d98b62', '<path d="M9 17.5V6l10-2v11.5"/><circle class="acc" cx="6.5" cy="17.5" r="2.5"/><circle class="acc" cx="16.5" cy="15.5" r="2.5"/>'],
    window: ['#8fb6bf', '<path class="acc" d="M3 7a2.5 2.5 0 0 1 2.5-2.5h13A2.5 2.5 0 0 1 21 7v1.5H3z"/><rect x="3" y="4.5" width="18" height="15" rx="2.5"/>'],
    textsize: ['#e2bd76', '<path d="M3 19L8.5 5l5.5 14M5.2 14h6.6M15 19l3-7.5 3 7.5M16 16.5h4"/>'],
    pin: ['#d9675f', '<path class="acc" d="M9 3.5h6l-1 5 3.5 3.5v1.5h-11V12L10 8.5z"/><path d="M12 13.5v7"/>'],
    motion: ['#93b46a', '<circle class="acc" cx="15.5" cy="12" r="4.5"/><path d="M3 9h6M2.5 12h5M3 15h6"/>'],
    help: ['#8fb6bf', `<circle class="acc" cx="12" cy="12" r="9"/><path d="M9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.7.3-1 .9-1 1.7v.5"/>${dot(12, 17)}`],
    book: ['#e2bd76', '<path class="acc" d="M12 6.5C10 5 7 4.5 3.5 5v13c3.5-.5 6.5 0 8.5 1.5 2-1.5 5-2 8.5-1.5V5C17 4.5 14 5 12 6.5z"/><path d="M12 6.5v13"/>'],
    map: ['#cfe0b0', '<path class="acc" d="M3.5 6l5.5-2 6 2 5.5-2v14l-5.5 2-6-2-5.5 2z"/><path d="M9 4v14M15 6v14"/>'],
    minimize: ['#8fb6bf', '<rect class="acc" x="3.5" y="4.5" width="17" height="15" rx="2.5"/><path d="M8 15h8"/>'],
    exit: ['#d98b62', `<path class="acc" d="M13 3.5H6a1.5 1.5 0 0 0-1.5 1.5v14A1.5 1.5 0 0 0 6 20.5h7z"/><path d="M13 12h8M18 9l3 3-3 3"/>${dot(10, 12)}`],
    close: ['none', '<path d="M6.5 6.5l11 11M17.5 6.5l-11 11"/>'],
    back: ['none', '<path d="M15 5l-7 7 7 7"/>'],
    next: ['none', '<path d="M9 5l7 7-7 7"/>'],
    keyboard: ['#f3e6cd', `<rect class="acc" x="2.5" y="6" width="19" height="12" rx="2.5"/>${dot(6.5, 10)}${dot(9.8, 10)}${dot(13.1, 10)}${dot(16.4, 10)}${dot(6.5, 13.8)}${dot(17.5, 13.8)}<path d="M9.5 14h5"/>`],
    coin: ['#ffd36d', '<circle class="acc" cx="12" cy="12" r="8.5"/><circle cx="12" cy="12" r="5.3" opacity=".5"/><path d="M12 9.3v5.4"/>'],
    food: ['#e2bd76', '<path class="acc" d="M5.5 10.5a3.5 3.5 0 0 1 2.5-6h8a3.5 3.5 0 0 1 2.5 6V19a1.5 1.5 0 0 1-1.5 1.5H7A1.5 1.5 0 0 1 5.5 19z"/><path d="M9.5 10v4M14.5 10v4"/>'],
    seed: ['#d6a86a', '<path class="acc" d="M12 3.5c4 3 5.5 7 5.5 10a5.5 5.5 0 0 1-11 0c0-3 1.5-7 5.5-10z"/><path d="M12 8.5c-1.5 2-2 4-1.5 6.5" opacity=".55"/>'],
    water: ['#8fb6bf', '<path class="acc" d="M12 3.5s6 6.4 6 10.5a6 6 0 0 1-12 0c0-4.1 6-10.5 6-10.5z"/><path d="M9.3 14.2a2.8 2.8 0 0 0 2.2 2.8" stroke="#fff"/>'],
    sickle: ['#c6d3d6', '<path class="acc" d="M6.5 6.5C10 3 17 3.5 19.5 8.5c-3-2.3-7.5-2.5-10.5.3z"/><path d="M9 8.8L4.5 20"/>'],
    lock: ['#e2bd76', '<rect class="acc" x="5" y="10.5" width="14" height="10" rx="2.5"/><path d="M8 10.5V8a4 4 0 0 1 8 0v2.5M12 14.5v2"/>'],
    unlock: ['#cfe0b0', '<rect class="acc" x="5" y="10.5" width="14" height="10" rx="2.5"/><path d="M8 10.5V8a4 4 0 0 1 7.7-1.5M12 14.5v2"/>'],
    check: ['#93b46a', '<circle class="acc" cx="12" cy="12" r="9"/><path d="M7.5 12.5l3 3 6-6.5"/>'],
    star: ['#ffd36d', `<path class="acc" d="${star(12, 12.6, 9.2, 4.3)}"/>`],
    heart: ['#e58a7f', '<path class="acc" d="M12 20s-7.5-4.6-7.5-10A4.3 4.3 0 0 1 12 7.3 4.3 4.3 0 0 1 19.5 10c0 5.4-7.5 10-7.5 10z"/>'],
    gift: ['#d9675f', `<rect class="acc" x="4" y="10" width="16" height="10.5" rx="1.5"/><rect x="3" y="7" width="18" height="3.5" rx="1" fill="${CREAM}"/><path d="M12 7v13.5M12 7c-1.5-3-5-3.5-5-1.5S10 7 12 7zM12 7c1.5-3 5-3.5 5-1.5S14 7 12 7z"/>`],
    shop: ['#d98b62', '<path class="acc" d="M3.5 9.5L5 4.5h14l1.5 5z"/><path d="M5 9.5v10h14v-10M10 19.5v-5h4v5"/>'],
    trophy: ['#ffd36d', '<path class="acc" d="M7 4.5h10v4a5 5 0 0 1-10 0z"/><path d="M7 6H4.5a2.5 2.5 0 0 0 2.8 3.5M17 6h2.5a2.5 2.5 0 0 1-2.8 3.5M12 13.5V17M8.5 20h7M9.5 17h5"/>'],
    clock: ['#e4f0f1', '<circle class="acc" cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>'],
    skill: ['#ffd36d', '<path class="acc" d="M11 4c.6 4.5 2.5 6.6 8 7.5-5.5.9-7.4 3-8 8.5-.6-5.5-2.5-7.6-8-8.5 5.5-.9 7.4-3 8-7.5z"/><path d="M19 3v3.5M17.25 4.75h3.5"/>'],
    shield: ['#8fb6bf', '<path class="acc" d="M12 3.5l7 2.5v5.5c0 4.5-3 7.5-7 9-4-1.5-7-4.5-7-9V6z"/><path d="M9 12l2 2 4-4"/>'],
    play: ['#93b46a', '<path class="acc" d="M8 5.5v13l10.5-6.5z"/>'],
    pause: ['#e2bd76', '<rect class="acc" x="6.5" y="5" width="4" height="14" rx="1.2"/><rect class="acc" x="13.5" y="5" width="4" height="14" rx="1.2"/>'],
    reset: ['none', '<path d="M4.5 12a7.5 7.5 0 1 0 2.2-5.3"/><path d="M4.5 4.5v4.2h4.2"/>'],
    info: ['#e4f0f1', `<circle class="acc" cx="12" cy="12" r="9"/><path d="M12 11v5.5"/>${dot(12, 7.8)}`],
    warning: ['#ffd36d', `<path class="acc" d="M12 4L2.8 19.5h18.4z"/><path d="M12 10v4.5"/>${dot(12, 17)}`],
    radish: ['#e58a7f', `<path class="acc" d="M12 8.5c3.8 0 6 2.3 6 5.3 0 3.6-3.4 6.2-6 7.7-2.6-1.5-6-4.1-6-7.7 0-3 2.2-5.3 6-5.3z"/><path fill="${LEAF}" d="M12 8.5C10.5 6 8 5 6.5 5.5 7 7.5 9.5 9 12 8.5z"/><path fill="${LEAF}" d="M12 8.5c1.5-2.5 4-3.5 5.5-3-.5 2-3 3.5-5.5 3z"/><path d="M12 8.5V4M10 13.5c.5-.8 1.5-1.2 2.5-1"/>`],
    paw: ['#e3a9a4', '<ellipse class="acc" cx="12" cy="15.5" rx="4.5" ry="3.8"/><circle class="acc" cx="6" cy="10.5" r="1.9"/><circle class="acc" cx="9.6" cy="6.8" r="1.9"/><circle class="acc" cx="14.4" cy="6.8" r="1.9"/><circle class="acc" cx="18" cy="10.5" r="1.9"/>'],
    sprout: ['#93b46a', '<path d="M12 20.5V11M8 20.5h8"/><path class="acc" d="M12 13C12 8.5 8.5 6 4.5 6.5 4.5 10.5 7.5 13 12 13z"/><path class="acc" d="M12 11c0-4 3-6.5 7.5-6.5 0 4-3 6.5-7.5 6.5z"/>'],
    pot: ['#d98b62', `<path class="acc" d="M5.5 11.5h13l-1.7 8.2a1.5 1.5 0 0 1-1.5 1.3H8.7a1.5 1.5 0 0 1-1.5-1.3z"/><path d="M4.5 11.5h15M12 11.5V7"/><path fill="${LEAF}" d="M12 7.5C12 5 10 3.5 7.5 3.5c0 2.5 2 4 4.5 4zM12 7c0-2 1.6-3.3 3.8-3.3 0 2-1.6 3.3-3.8 3.3z"/>`],
    bowl: ['#e2bd76', '<path class="acc" d="M3.5 11.5h17a8.5 7 0 0 1-17 0z"/><path d="M8.5 20h7M9 8.5c0-1.5 1-1.5 1-3M13.5 8.5c0-1.5 1-1.5 1-3"/>'],
    house: ['#d98b62', '<path class="acc" d="M2.8 11.5L12 3.8l9.2 7.7z"/><path d="M5.5 11.5V20h13v-8.5M10 20v-5h4v5"/>'],
    gamepad: ['#8fb6bf', `<path class="acc" d="M7.5 7.5h9a4.5 4.5 0 0 1 4.4 5.3l-.7 3.7a2.2 2.2 0 0 1-3.8 1.1l-1.6-2.1H9.2l-1.6 2.1a2.2 2.2 0 0 1-3.8-1.1l-.7-3.7A4.5 4.5 0 0 1 7.5 7.5z"/><path d="M8 10.5v3M6.5 12h3"/>${dot(15.5, 11)}${dot(17.5, 13)}`],
    card: ['#e2bd76', `<rect class="acc" x="5.5" y="3.5" width="13" height="17" rx="2"/><path d="${star(12, 12.3, 4.2, 1.9)}"/>`],
    flag: ['#d9675f', '<path d="M5.5 21V3.5"/><path class="acc" d="M5.5 4.5h12l-2.5 4 2.5 4h-12"/>'],
    bell: ['#e2bd76', '<path class="acc" d="M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 1.5h-15z"/><path d="M10 20.5a2 2 0 0 0 4 0M12 5V3.5"/>'],
    speed: ['#8fb6bf', '<path class="acc" d="M3.5 6v12l8-6zM12 6v12l8-6z"/>'],
    eye: ['#e4f0f1', `<path class="acc" d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="3" fill="${INK}"/>`],
    plus: ['none', '<path d="M12 5v14M5 12h14"/>'],
    minus: ['none', '<path d="M5 12h14"/>'],
    report: ['#fbf1dd', `<rect class="acc" x="5" y="4.5" width="14" height="16.5" rx="2"/><rect x="9" y="3" width="6" height="3.5" rx="1" fill="${CREAM}"/><path d="M8.5 11h7M8.5 14.5h7M8.5 18h4"/>`],
    tools: ['#c6d3d6', '<path class="acc" d="M14.5 3.8a4.5 4.5 0 0 0-5.2 6L3.8 15.3a1.9 1.9 0 0 0 2.7 2.7L12 12.5a4.5 4.5 0 0 0 6-5.2l-2.7 2.7-2.6-.7-.7-2.6z"/>'],
    moon: ['#ffd36d', '<path class="acc" d="M19.5 14.5A8 8 0 0 1 9.5 4.5a8 8 0 1 0 10 10z"/>'],
    chair: ['#cf9a5f', '<path class="acc" d="M7.5 4h9a1 1 0 0 1 1 1v7h-11V5a1 1 0 0 1 1-1z"/><path d="M5 12h14v3H5zM6.5 15v5.5M17.5 15v5.5"/>'],
    shirt: ['#8fb6bf', '<path class="acc" d="M8.5 3.5l-5 3 2 4 2-1v11h9v-11l2 1 2-4-5-3c-.5 1.5-1.8 2.5-3.5 2.5S9 5 8.5 3.5z"/>'],
    wave: ['none', '<path d="M3 9.5c2-2 4-2 6 0s4 2 6 0 4-2 6 0M3 14.5c2-2 4-2 6 0s4 2 6 0 4-2 6 0"/>'],
    sword: ['#c6d3d6', '<path class="acc" d="M20 4v3l-9.5 9.5-3-3L17 4z"/><path d="M5.5 12.5l6 6M7 17l-3 3"/>'],
    fence: ['#e8c08a', '<path class="acc" d="M5 7l2-2.5L9 7v13H5zM10 7l2-2.5L14 7v13h-4zM15 7l2-2.5L19 7v13h-4z"/><path d="M3 10.5h18M3 16h18"/>'],
    camera: ['#8fb6bf', `<path class="acc" d="M4 8h3l1.5-2.5h7L17 8h3a1 1 0 0 1 1 1v9.5a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V9a1 1 0 0 1 1-1z"/><circle cx="12" cy="13.5" r="3.5" fill="${CREAM}"/>`],
    tray: ['#e4f0f1', '<path class="acc" d="M3.5 13.5l2.5-8h12l2.5 8v5a1.5 1.5 0 0 1-1.5 1.5H5a1.5 1.5 0 0 1-1.5-1.5z"/><path d="M3.5 13.5h5l1 2h5l1-2h5"/>'],
    leaf: ['#93b46a', '<path class="acc" d="M5 19C5 10 10 4.5 19.5 4.5 19.5 14 14 19 5 19z"/><path d="M5 19c3-3.5 6-6.5 10-10"/>'],
    satchel: ['#cf9a5f', '<path class="acc" d="M4.5 9.5h15l-1 10a1.5 1.5 0 0 1-1.5 1.3H7a1.5 1.5 0 0 1-1.5-1.3z"/><path d="M8.5 9.5V7a3.5 3.5 0 0 1 7 0v2.5M4.5 9.5c2 2.5 13 2.5 15 0M12 12.5v2"/>'],
    menu: ['none', '<path d="M4.5 7h15M4.5 12h15M4.5 17h15"/>'],
    sparkle: ['#ffd36d', '<path class="acc" d="M12 3c.7 5 3 7.3 9 8-6 .7-8.3 3-9 9-.7-6-3-8.3-9-9 6-.7 8.3-3 9-8z"/>'],
    target: ['#e58a7f', '<circle class="acc" cx="12" cy="12" r="8.5"/><circle cx="12" cy="12" r="4.5" fill="#fffcf4"/><circle cx="12" cy="12" r="1.2" fill="#4a3221"/>'],
    swap: ['none', '<path d="M4.5 8.5h14l-3.5-3.5M19.5 15.5h-14l3.5 3.5"/>'],
  };

  function svg(name, opts = {}) {
    const def = ICONS[name];
    if (!def) throw new Error('unknown icon ' + name);
    const [acc, body] = def;
    const mono = !!opts.mono, size = opts.size || 24, sw = opts.sw || 2;
    const stroke = mono ? 'currentColor' : INK;
    const accFill = mono ? 'currentColor" fill-opacity=".22' : acc;
    const inner = body.replace(/class="acc"/g, `fill="${accFill}"`)
      .replace(/fill="#4a3221"/g, `fill="${stroke}"`)
      .replace(/fill="#93b46a"/g, mono ? 'fill="currentColor" fill-opacity=".22"' : `fill="${LEAF}"`)
      .replace(/fill="#fffcf4"/g, mono ? 'fill="none"' : `fill="${CREAM}"`);
    const ns = opts.inline ? '' : ' xmlns="http://www.w3.org/2000/svg"';
    return `<svg${ns} viewBox="0 0 24 24" width="${size}" height="${size}" fill="none" stroke="${stroke}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round">${inner}</svg>`;
  }

  const api = { ICONS, svg, names: Object.keys(ICONS) };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else {
    root.Icons = api;
    const hydrate = () => document.querySelectorAll('i[data-i]').forEach(el => {
      el.outerHTML = svg(el.dataset.i, { inline: true, mono: el.hasAttribute('data-mono'), size: Number(el.dataset.size) || 24, sw: Number(el.dataset.sw) || 2 });
    });
    root.hydrateIcons = hydrate;
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', hydrate); else hydrate();
  }
})(typeof window !== 'undefined' ? window : globalThis);
