// Screen helpers: hydrate art slots and character placeholders, then icons (icons.js).
// <div class="art tone-meadow" data-art="P-BTL-01" data-label="战场底图"></div>
// <span class="bun" data-bun="#c2704a" data-size="56"></span>
(function () {
  const INK = '#4a3221';
  function bun(color, size, mood) {
    const eyes = mood === 'sleep'
      ? `<path d="M21 39q4 3 8 0M35 39q4 3 8 0" fill="none" stroke="${INK}" stroke-width="2" stroke-linecap="round"/>`
      : `<circle cx="25" cy="39" r="2.4" fill="${INK}"/><circle cx="39" cy="39" r="2.4" fill="${INK}"/><circle cx="25.8" cy="38.2" r=".8" fill="#fff"/><circle cx="39.8" cy="38.2" r=".8" fill="#fff"/>`;
    return `<svg viewBox="0 0 64 64" width="${size}" height="${size}">
      <ellipse cx="32" cy="58" rx="18" ry="3.5" fill="rgba(74,50,33,.18)"/>
      <ellipse cx="23" cy="15" rx="5.5" ry="12" transform="rotate(-14 23 15)" fill="${color}" stroke="${INK}" stroke-width="2"/>
      <ellipse cx="41" cy="15" rx="5.5" ry="12" transform="rotate(14 41 15)" fill="${color}" stroke="${INK}" stroke-width="2"/>
      <ellipse cx="23" cy="16" rx="2.4" ry="7.5" transform="rotate(-14 23 16)" fill="#fff" opacity=".45"/>
      <ellipse cx="41" cy="16" rx="2.4" ry="7.5" transform="rotate(14 41 16)" fill="#fff" opacity=".45"/>
      <path d="M10 42c0-11 9.5-18 22-18s22 7 22 18c0 9-8 14-22 14S10 51 10 42z" fill="${color}" stroke="${INK}" stroke-width="2"/>
      <path d="M16 36c2-5 7-8 13-8.5" fill="none" stroke="#fff" stroke-width="2.5" stroke-linecap="round" opacity=".6"/>
      ${eyes}
      <ellipse cx="20" cy="45" rx="3.6" ry="2.2" fill="#e58a7f" opacity=".55"/>
      <ellipse cx="44" cy="45" rx="3.6" ry="2.2" fill="#e58a7f" opacity=".55"/>
      <path d="M29 44q1.5 1.6 3 0 1.5 1.6 3 0" fill="none" stroke="${INK}" stroke-width="1.6" stroke-linecap="round"/>
    </svg>`;
  }
  function hydrate() {
    document.querySelectorAll('[data-art]').forEach(el => {
      if (el.querySelector(':scope > .art-tag')) return;
      const t = document.createElement('span');
      t.className = 'art-tag';
      t.textContent = 'ART ' + el.dataset.art + (el.dataset.label ? ' · ' + el.dataset.label : '');
      el.appendChild(t);
    });
    document.querySelectorAll('[data-bun]').forEach(el => {
      el.innerHTML = bun(el.dataset.bun || '#e8c08a', Number(el.dataset.size) || 48, el.dataset.mood);
    });
    if (window.hydrateIcons) window.hydrateIcons();
  }
  window.UI = { bun, hydrate };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', hydrate); else hydrate();
})();
