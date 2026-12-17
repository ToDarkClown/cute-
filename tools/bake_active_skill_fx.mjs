// Unified offline Anormal VFX Pix baker (1.A hue-harmonized cel-shaded + 2.B Sakuga energy)
// for all 7 active skills of Garden Guard (10 animated 256x256 @ 24fps sheets):
//   1. whistle_focus (顺垄豆车): cart_charge_b (16f) + cart_impact_b (16f)
//   2. radish_aid    (萝卜汤)  : soup_heal_b   (20f)
//   3. grass_hedge   (扫叶大耙): rake_gale_b   (20f)
//   4. radish_decoy  (弹弓稻草人): straw_drop_b (18f) + straw_hit_b (14f)
//   5. bean_bomb     (开工鼓)  : drum_aura_b   (20f) + drum_volley_b (16f)
//   6. quiet_whistle (收声哨)  : quiet_snap_b  (18f)
//   7. store_bolt    (应急修补): repair_mend_b (18f)
// Uses local MIT Anormal VFX Pix SDK strictly offline; zero external demo pixels or audio copied.
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const [anormalDir, outDir] = process.argv.slice(2);
if (!anormalDir || !outDir) {
  throw new Error("Usage: node tools/bake_active_skill_fx.mjs <anormal-vfx-pix-dir> <raw-out-dir>");
}

const sdk = path.resolve(anormalDir, "vfx-studio/sdk");
const loadSdk = (rel) => import(pathToFileURL(path.resolve(sdk, rel)).href);

const { renderClip } = await loadSdk("core/pipeline.js");
const { createRegistry } = await loadSdk("assets/registry.js");
const { encodePngRgba } = await loadSdk("core/media-encode.js");
const { clamp, easeOutCubic, fbm2, lerp, smoothstep, mulberry32 } = await loadSdk("core/math.js");

const W = 256;
const H = 256;
const FPS = 24;

const outExpo64 = (x) => { const t = clamp(x, 0, 1); return t >= 1 ? 1 : 1 - Math.pow(2, -6.4 * t); };
const outExpo72 = (x) => { const t = clamp(x, 0, 1); return t >= 1 ? 1 : 1 - Math.pow(2, -7.2 * t); };
const outExpo74 = (x) => { const t = clamp(x, 0, 1); return t >= 1 ? 1 : 1 - Math.pow(2, -7.4 * t); };
const outQuart = (x) => 1 - Math.pow(1 - clamp(x, 0, 1), 4);
const inQuad = (x) => { const t = clamp(x, 0, 1); return t * t; };

// ============================================================================
// Shared Sakuga Cel Primitives
// ============================================================================
function drawTaperedStream(surf, pts, wPeak, lvEdge, lvMid, lvCore, leadBias = 0.66, opts = {}) {
  if (pts.length < 3 || wPeak < 0.55) return;
  const subMul = opts.subMul ?? 1.75;
  const powLead = opts.powLead ?? 0.76;
  const powTail = opts.powTail ?? 0.52;
  const offK = opts.offK ?? 0.12;
  const coreThr = opts.coreThr ?? 0.30;
  const uThr = opts.uThr ?? 0.24;
  const midThr = opts.midThr ?? 0.70;
  const n = pts.length - 1;
  for (let i = 0; i < n; i++) {
    const u0 = i / n, u1 = (i + 1) / n;
    const p0 = pts[i], p1 = pts[i + 1];
    const dx = p1[0] - p0[0], dy = p1[1] - p0[1];
    const segLen = Math.hypot(dx, dy);
    if (segLen < 0.05) continue;
    const sub = Math.max(2, Math.ceil(segLen * subMul));
    const tx = dx / segLen, ty = dy / segLen;
    const nx = -ty, ny = tx;
    for (let s = 0; s <= sub; s++) {
      const f = s / sub;
      const u = lerp(u0, u1, f);
      const x = lerp(p0[0], p1[0], f);
      const y = lerp(p0[1], p1[1], f);
      const profile = u < leadBias
        ? Math.pow(u / leadBias, powLead)
        : Math.pow((1 - u) / (1 - leadBias), powTail);
      const hw = wPeak * profile;
      if (hw < 0.5) continue;
      const rad = Math.max(2, Math.ceil(hw * 2.3));
      for (let j = 0; j <= rad; j++) {
        const k = (j / rad) * 2 - 1;
        const coreD = Math.abs(k - offK);
        let lv = lvEdge;
        if (coreD < coreThr && u > uThr) lv = lvCore;
        else if (coreD < midThr) lv = lvMid;
        surf.put(x + nx * k * hw, y + ny * k * hw, lv, tx, ty);
      }
    }
  }
}

const RAKE_STREAM = { subMul: 1.7, powLead: 0.78, powTail: 0.52, offK: 0.14, coreThr: 0.28, uThr: 0.28, midThr: 0.68 };
const FINAL3_STREAM = { subMul: 1.75, powLead: 0.76, powTail: 0.54, offK: 0.12, coreThr: 0.30, uThr: 0.22, midThr: 0.70 };

function drawWindCurl(surf, cx, cy, r0, dirY, rot, thick, env, lvCore = 6) {
  if (env < 0.08 || thick * env < 0.75) return;
  const pts = [];
  const segs = 38;
  for (let i = 0; i <= segs; i++) {
    const u = i / segs;
    const ang = rot + u * Math.PI * 2.15 * dirY;
    const r = r0 * Math.pow(1 - u * 0.85, 1.05);
    pts.push([cx + Math.cos(ang) * r, cy + Math.sin(ang) * r * 0.86]);
  }
  drawTaperedStream(surf, pts, thick * env, 2, 4, lvCore, 0.30, RAKE_STREAM);
}

function drawCelStar(surf, cx, cy, rx, ry, rot = 0, lvCore = 6, lvEdge = 4) {
  if (rx < 2 || ry < 2) return;
  const ca = Math.cos(rot), sa = Math.sin(rot);
  const pad = Math.ceil(Math.max(rx, ry)) + 2;
  const x0 = Math.max(3, Math.floor(cx - pad));
  const x1 = Math.min(surf.w - 4, Math.ceil(cx + pad));
  const y0 = Math.max(3, Math.floor(cy - pad));
  const y1 = Math.min(surf.h - 4, Math.ceil(cy + pad));
  for (let y = y0; y <= y1; y++) {
    for (let x = x0; x <= x1; x++) {
      const dx0 = x - cx, dy0 = y - cy;
      const lx = Math.abs(dx0 * ca + dy0 * sa) / Math.max(1, rx);
      const ly = Math.abs(-dx0 * sa + dy0 * ca) / Math.max(1, ry);
      const s = Math.sqrt(lx) + Math.sqrt(ly);
      if (s > 1.0) continue;
      surf.put(x, y, s < 0.54 ? lvCore : (s < 0.78 ? Math.max(2, lvCore - 1) : lvEdge));
    }
  }
}

function drawRakeCelStar(surf, cx, cy, rx, ry) {
  const x0 = Math.max(3, Math.floor(cx - rx - 1));
  const x1 = Math.min(surf.w - 4, Math.ceil(cx + rx + 1));
  const y0 = Math.max(3, Math.floor(cy - ry - 1));
  const y1 = Math.min(surf.h - 4, Math.ceil(cy + ry + 1));
  for (let y = y0; y <= y1; y++) {
    for (let x = x0; x <= x1; x++) {
      const dx = Math.abs(x - cx) / Math.max(1, rx);
      const dy = Math.abs(y - cy) / Math.max(1, ry);
      const s = Math.sqrt(dx) + Math.sqrt(dy);
      if (s > 1.0) continue;
      surf.put(x, y, s < 0.56 ? 6 : (s < 0.80 ? 5 : 4), 1, 0);
    }
  }
}

function drawRakeLeaf(surf, cx, cy, length, angle, bend, spinFlip, lvBase) {
  const halfWMax = length * 0.17;
  const ca = Math.cos(angle), sa = Math.sin(angle);
  const steps = Math.max(12, Math.ceil(length * 2.2));
  for (let i = 0; i <= steps; i++) {
    const u = i / steps;
    const s = (u - 0.5) * length;
    const widthProfile = Math.pow(Math.sin(u * Math.PI), 0.82) * (0.85 + 0.28 * Math.sin(u * Math.PI * 0.85));
    const hw = halfWMax * widthProfile * (0.42 + 0.58 * Math.abs(spinFlip));
    const curveY = Math.sin(u * Math.PI) * bend * length * 0.18;
    const samples = Math.max(2, Math.ceil(hw * 2.5));
    for (let j = 0; j <= samples; j++) {
      const k = (j / samples) * 2 - 1;
      const wx = cx + s * ca - (curveY + k * hw) * sa;
      const wy = cy + s * sa + (curveY + k * hw) * ca;
      const ak = Math.abs(k);
      let lv = lvBase;
      if (ak < 0.22 && u > 0.16 && u < 0.82) lv = Math.min(6, lvBase + 2);
      else if (k < -0.15) lv = Math.min(5, lvBase + 1);
      surf.put(wx, wy, lv, ca, sa);
    }
  }
}

function drawSlenderLeaf(surf, cx, cy, length, angle, bend, spinFlip, lvBase = 3, widthRatio = 0.20, minSteps = 12, sampMul = 2.5, uMax = 0.84, uMin = 0.15) {
  const halfWMax = length * widthRatio;
  const ca = Math.cos(angle), sa = Math.sin(angle);
  const steps = Math.max(minSteps, Math.ceil(length * 2.2));
  for (let i = 0; i <= steps; i++) {
    const u = i / steps;
    const s = (u - 0.5) * length;
    const hw = halfWMax * Math.pow(Math.sin(u * Math.PI), 0.78) * (0.45 + 0.55 * Math.abs(spinFlip));
    const curveY = Math.sin(u * Math.PI) * bend * length * 0.16;
    const samples = Math.max(2, Math.ceil(hw * sampMul));
    for (let j = 0; j <= samples; j++) {
      const k = (j / samples) * 2 - 1;
      const wx = cx + s * ca - (curveY + k * hw) * sa;
      const wy = cy + s * sa + (curveY + k * hw) * ca;
      const ak = Math.abs(k);
      let lv = lvBase;
      if (ak < 0.24 && u > uMin && u < uMax) lv = Math.min(6, lvBase + 2);
      else if (k < -0.15) lv = Math.min(5, lvBase + 1);
      surf.put(wx, wy, lv, ca, sa);
    }
  }
}

function drawDroplet(surf, cx, cy, len, wid, angle, lvCore = 6, lvMid = 4) {
  const ca = Math.cos(angle), sa = Math.sin(angle);
  const steps = Math.max(10, Math.ceil(len * 2.2));
  for (let i = 0; i <= steps; i++) {
    const u = i / steps;
    const s = (u - 0.5) * len;
    const hw = wid * Math.pow(u, 0.78) * Math.sqrt(Math.max(0, 1 - Math.pow(Math.max(0, u - 0.65) / 0.35, 2)));
    const samps = Math.max(2, Math.ceil(hw * 2.4));
    for (let j = 0; j <= samps; j++) {
      const k = (j / samps) * 2 - 1;
      const wx = cx + s * ca - (k * hw) * sa;
      const wy = cy + s * sa + (k * hw) * ca;
      const lv = Math.abs(k + 0.18) < 0.36 && u > 0.35 ? lvCore : (Math.abs(k) < 0.78 ? lvMid : Math.max(2, lvMid - 1));
      surf.put(wx, wy, lv, ca, sa);
    }
  }
}

function drawShard(surf, cx, cy, len, wid, angle, lvCore = 6, lvMid = 4) {
  const ca = Math.cos(angle), sa = Math.sin(angle);
  const pts = [
    [cx + len * 0.62 * ca, cy + len * 0.62 * sa],
    [cx - len * 0.08 * ca - wid * 0.55 * sa, cy - len * 0.08 * sa + wid * 0.55 * ca],
    [cx - len * 0.52 * ca, cy - len * 0.52 * sa],
    [cx - len * 0.04 * ca + wid * 0.45 * sa, cy - len * 0.04 * sa - wid * 0.45 * ca],
  ];
  surf.poly(pts, (x, y) => {
    const dx = x - cx, dy = y - cy;
    const lx = dx * ca + dy * sa;
    const ly = -dx * sa + dy * ca;
    if (lx > len * 0.06 && ly < wid * 0.14) return lvCore;
    if (lx > -len * 0.18) return lvMid;
    return Math.max(2, lvMid - 1);
  }, ca, sa);
}

const drawFlameTongue = (surf, pts, wPeak, lvEdge = 2, lvMid = 4, lvCore = 6) =>
  drawTaperedStream(surf, pts, wPeak, lvEdge, lvMid, lvCore, 0.34);

// ============================================================================
// 1. WHISTLE_FOCUS (顺垄豆车) — cart_charge_b (16f) + cart_impact_b (16f)
// ============================================================================
const cartChargeShell = {
  id: "cart_charge_shell",
  type: "body",
  archetype: "detached",
  durationSec: 15 / FPS,
  audio: { material: "flame" },
  draw(surf, t) {
    const CX = 148, CY = 128;
    const phase = (t * FPS) / 16.0;
    const pulse = Math.sin(phase * Math.PI * 4.0);
    const bounceY = Math.sin(phase * Math.PI * 6.0) * 3.0;
    for (const side of [-1, 1]) {
      const pts = [];
      const tailLen = 112 + pulse * 10;
      for (let i = 0; i <= 18; i++) {
        const u = i / 18;
        const x = CX + 30 - (1 - u) * tailLen;
        const flare = Math.pow(1 - u, 0.65) * (40 + pulse * 5) + Math.sin(u * Math.PI * 2.2 - phase * 14) * 5.5;
        pts.push([x, CY + bounceY + side * flare]);
      }
      drawTaperedStream(surf, pts, 14.5 + pulse * 2.0, 2, 4, 6, 0.78);
      const inner = [];
      for (let i = 0; i <= 14; i++) {
        const u = i / 14;
        inner.push([
          CX + 14 - (1 - u) * (88 + pulse * 8),
          CY + bounceY + side * (16 + Math.pow(1 - u, 0.8) * 14) + Math.sin(u * 9 - phase * 16) * 4
        ]);
      }
      drawTaperedStream(surf, inner, 8.2, 2, 4, 5, 0.72);
    }
    const jetPts = [];
    for (let i = 0; i <= 16; i++) {
      const u = i / 16;
      jetPts.push([CX - 10 - (1 - u) * (108 + pulse * 14), CY + bounceY + Math.sin(u * 10 - phase * 18) * 4.5 * (1 - u)]);
    }
    drawTaperedStream(surf, jetPts, 17.0, 2, 4, 6, 0.84);
    const shockPts = [];
    for (let i = 0; i <= 22; i++) {
      const a = lerp(-1.22, 1.22, i / 22);
      shockPts.push([CX + 26 + Math.cos(a) * 34 - Math.abs(Math.sin(a)) * 12, CY + bounceY + Math.sin(a) * (48 + pulse * 4)]);
    }
    drawTaperedStream(surf, shockPts, 9.2, 3, 5, 6, 0.50);
    const bx = CX + 4, by = CY + bounceY;
    for (let y = Math.floor(by - 32); y <= Math.ceil(by + 32); y++) {
      for (let x = Math.floor(bx - 42); x <= Math.ceil(bx + 44); x++) {
        const dx = (x - bx) / 40.0;
        const dy = (y - by) / (23.0 * (1 - Math.max(0, dx) * 0.28));
        const d = Math.hypot(dx, dy);
        if (d > 1.0) continue;
        const shade = dx * 0.55 - dy * 0.45 + (1 - d) * 0.35;
        let lv = 2;
        if (dx > 0.48 && Math.abs(dy) < 0.62) lv = 6;
        else if (shade > 0.48) lv = 5;
        else if (shade > 0.14) lv = 4;
        else if (shade > -0.18) lv = 3;
        surf.put(x, y, lv, 1, 0);
      }
    }
    drawCelStar(surf, CX + 44, CY + bounceY, 16 + pulse * 3, 10, 0, 6, 5);
    return { impact: 0.4, energy: 0.9, headX: CX + 40, headY: CY, width: 32, maxWidth: 42, erode: 0, length: 140, head: 1 };
  }
};

const cartChargeSparks = {
  id: "cart_charge_sparks",
  type: "body",
  archetype: "detached",
  durationSec: 15 / FPS,
  audio: { material: "flame" },
  draw(surf, t) {
    const CX = 152, CY = 128;
    const phase = (t * FPS) / 16.0;
    const rng = mulberry32(901);
    for (let i = 0; i < 10; i++) {
      const off = rng();
      const u = (phase + off) % 1.0;
      const side = i % 2 === 0 ? 1 : -1;
      const sx = CX + 22 - u * (135 + rng() * 35);
      const sy = CY + side * (16 + u * (38 + rng() * 24)) + Math.sin(u * 9 + i) * 5;
      const len = (14 + rng() * 14) * (1 - u * 0.6);
      if (sx > 12 && sx < 244 && sy > 12 && sy < 244) {
        drawDroplet(surf, sx, sy, len, len * 0.24, Math.PI + side * 0.22, 6, 4);
      }
    }
    return { impact: 0, energy: 0.6, headX: CX, headY: CY, width: 14, maxWidth: 20, erode: 0, length: 90, head: 1 };
  }
};

const cartImpactStar = {
  id: "cart_impact_star",
  type: "body",
  archetype: "impact",
  durationSec: 15 / FPS,
  audio: { material: "blast" },
  draw(surf, t) {
    const CX = 124, CY = 128, total = 15 / FPS;
    if (t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: CY, width: 4, maxWidth: 40, erode: 1, length: 80, head: 1 };
    const u = clamp(t / total, 0, 1);
    const pop = outExpo72(clamp(u * 3.8, 0, 1));
    const fade = smoothstep(clamp((u - 0.34) / 0.66, 0, 1));
    const env = 1 - fade;
    if (u < 0.22) {
      const fu = 1 - u / 0.22;
      drawCelStar(surf, CX + 6, CY, lerp(68, 96, u * 4.5) * fu, lerp(52, 76, u * 4.5) * fu, 0.16, 6, 5);
      drawCelStar(surf, CX + 4, CY, lerp(44, 68, u * 4.5) * fu, lerp(44, 68, u * 4.5) * fu, -0.58, 6, 4);
    }
    if (u < 0.72) {
      const ru = u / 0.72;
      const rx = lerp(18, 86, easeOutCubic(ru));
      const ry = lerp(24, 96, easeOutCubic(ru));
      const th = lerp(10.5, 1.8, ru) * env;
      if (th > 1.0) {
        for (let seg = 0; seg < 2; seg++) {
          const pts = [];
          const a0 = seg === 0 ? -1.48 : 1.72, a1 = seg === 0 ? 1.48 : 4.56;
          for (let k = 0; k <= 20; k++) {
            const a = lerp(a0, a1, k / 20);
            const wob = (fbm2(Math.cos(a) * 2.2 + ru * 3, Math.sin(a) * 2.2, 55) - 0.5) * 14 * ru;
            pts.push([CX + 8 * ru + Math.cos(a) * (rx + wob), CY + Math.sin(a) * (ry + wob)]);
          }
          drawTaperedStream(surf, pts, th * (seg === 0 ? 1.15 : 0.72), 2, 4, 6, 0.5);
        }
      }
    }
    const rng = mulberry32(411);
    for (let i = 0; i < 10; i++) {
      const baseA = (i / 10) * Math.PI * 2 + (rng() - 0.5) * 0.25;
      const forwardBoost = Math.cos(baseA) > 0 ? 1.38 : 0.84;
      const r0 = lerp(6, 46, easeOutCubic(u)) * forwardBoost;
      const len = lerp(64, 18, fade) * forwardBoost * (0.72 + rng() * 0.48) * pop;
      if (len < 6) continue;
      const ca = Math.cos(baseA), sa = Math.sin(baseA);
      const bend = (rng() - 0.5) * 14;
      drawTaperedStream(
        surf,
        [[CX + ca * r0, CY + sa * r0], [CX + ca * (r0 + len * 0.5) - sa * bend, CY + sa * (r0 + len * 0.5) + ca * bend], [CX + ca * (r0 + len), CY + sa * (r0 + len)]],
        lerp(8.8, 2.2, u) * env * (i % 2 === 0 ? 1.15 : 0.76), 2, 4, u < 0.45 ? 6 : 5, 0.30
      );
    }
    for (let j = 0; j < 9; j++) {
      const a = lerp(-2.2, 2.2, j / 8) + (rng() - 0.5) * 0.2;
      const dist = easeOutCubic(u) * (62 + rng() * 58);
      const px = CX + Math.cos(a) * dist + 14 * u;
      const py = CY + Math.sin(a) * dist + u * u * 26 - Math.sin(u * Math.PI) * 16;
      const sz = (7.5 + rng() * 5.0) * (1 - fade * 0.85);
      if (sz > 2.2 && px > 10 && px < 246 && py > 10 && py < 246) {
        surf.disk(px, py, sz * 0.65, 3);
        surf.disk(px + 1, py - 1, sz * 0.36, u < 0.5 ? 6 : 5);
      }
    }
    if (u < 0.38) {
      const r = lerp(28, 4, u / 0.38) * pop;
      surf.disk(CX, CY, r * 1.15, 4);
      surf.disk(CX, CY, r * 0.78, 6);
    }
    return { impact: u < 0.18 ? 1 - u / 0.18 : 0, energy: env, headX: CX, headY: CY, width: 32, maxWidth: 48, erode: fade, length: 120, head: pop };
  }
};

// ============================================================================
// 2. RADISH_AID (萝卜汤) — soup_heal_b (20f)
// ============================================================================
const soupHealBase = {
  id: "soup_heal_base",
  type: "body",
  archetype: "detached",
  durationSec: 19 / FPS,
  audio: { material: "holy" },
  draw(surf, t) {
    const CX = 128, FOOT = 186, total = 19 / FPS;
    if (t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: FOOT - 60, width: 8, maxWidth: 40, erode: 1, length: 140, head: 1 };
    const u = clamp(t / total, 0, 1);
    const fade = smoothstep(clamp((u - 0.56) / 0.44, 0, 1));
    const env = 1 - fade;
    if (u < 0.84) {
      const ru = u / 0.84;
      const rEnv = Math.sin(Math.pow(clamp(ru + 0.08, 0, 1), 0.40) * Math.PI);
      const rx = lerp(30, 68, easeOutCubic(ru)), ry = rx * 0.34;
      const pts = [];
      for (let i = 0; i <= 32; i++) {
        const a = (i / 32) * Math.PI * 2;
        const petal = 1 + Math.sin(a * 6 + ru * 3) * 0.06;
        pts.push([CX + Math.cos(a) * rx * petal, FOOT + Math.sin(a) * ry * petal]);
      }
      drawTaperedStream(surf, pts, 6.2 * rEnv, 2, 4, 6, 0.5);
      if (ru > 0.10) {
        const ru2 = (ru - 0.10) / 0.90;
        const rx2 = lerp(16, 48, easeOutCubic(ru2)), ry2 = rx2 * 0.34;
        const pts2 = [];
        for (let i = 0; i <= 26; i++) {
          const a = (i / 26) * Math.PI * 2;
          pts2.push([CX + Math.cos(a) * rx2, FOOT + Math.sin(a) * ry2]);
        }
        drawTaperedStream(surf, pts2, 4.2 * Math.sin(ru2 * Math.PI), 2, 4, 5, 0.5);
      }
    }
    if (u < 0.26) {
      const fu = u / 0.26;
      const fPop = Math.sin(clamp(fu + 0.15, 0, 1) * Math.PI);
      for (const side of [-1, 1]) {
        const bx = CX + side * lerp(28, 48, easeOutCubic(fu));
        drawTaperedStream(surf, [[CX + side * 22, FOOT + 2], [bx + side * 12, FOOT - lerp(38, 76, easeOutCubic(fu))], [bx - side * 6, FOOT - lerp(68, 148, easeOutCubic(fu))]], 7.6 * fPop, 2, 5, 6, 0.52);
      }
    }
    const rise = outExpo72(clamp(u * 1.32, 0, 1)) * 0.72 + u * 0.28;
    const maxH = lerp(64, 156, rise);
    for (let strand = 0; strand < 2; strand++) {
      const startH = Math.max(0, (u - 0.22) * 1.18) * maxH * 0.75;
      if (maxH - startH < 12) continue;
      const pts = [], phase0 = strand * Math.PI + u * 5.6;
      for (let i = 0; i <= 28; i++) {
        const h = lerp(startH, maxH, i / 28);
        const hNorm = h / 156.0;
        const rad = lerp(38, 56, Math.sin(hNorm * Math.PI * 0.85)) + Math.pow(hNorm, 2.2) * 18;
        const ang = phase0 + hNorm * Math.PI * 2.1;
        pts.push([CX + Math.cos(ang) * rad, FOOT - h + Math.sin(ang) * rad * 0.24]);
      }
      drawTaperedStream(surf, pts, lerp(11.5, 4.5, fade) * env, 2, 4, 6, 0.72);
    }
    const rng = mulberry32(612);
    for (let d = 0; d < 12; d++) {
      const delay = 0.06 + rng() * 0.22;
      const du = clamp((u - delay) / Math.max(0.28, 0.86 - delay), 0, 1);
      if (du <= 0 || du >= 1) continue;
      const side = d % 2 === 0 ? 1 : -1;
      const px = CX + side * (26 + rng() * 44) * easeOutCubic(du);
      const py = FOOT - (lerp(24, 138 + rng() * 34, outQuart(du)) - du * du * 22);
      const dScale = Math.sin(du * Math.PI);
      if (dScale > 0.2 && px > 10 && px < 246 && py > 10 && py < 246) {
        drawDroplet(surf, px, py, 16 * dScale, 5.2 * dScale, -Math.PI * 0.5 + side * 0.42 * du, 6, 4);
      }
    }
    return { impact: u < 0.16 ? 1 - u / 0.16 : 0, energy: env, headX: CX, headY: FOOT - maxH * 0.7, width: 28, maxWidth: 44, erode: fade, length: 150, head: rise };
  }
};

const soupHealGoldAccents = {
  id: "soup_heal_gold_accents",
  type: "body",
  archetype: "detached",
  durationSec: 19 / FPS,
  audio: { material: "holy" },
  draw(surf, t) {
    const CX = 128, FOOT = 186, total = 19 / FPS;
    if (t < 0.04 || t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: FOOT - 60, width: 6, maxWidth: 20, erode: 1, length: 100, head: 1 };
    const u = clamp((t - 0.04) / (total - 0.05), 0, 1);
    const fade = smoothstep(clamp((u - 0.54) / 0.46, 0, 1));
    const env = 1 - fade;
    const rise = outExpo72(clamp(u * 1.25, 0, 1)) * 0.68 + u * 0.32;
    const startH = Math.max(0, (u - 0.26) * 1.15) * 115, endH = lerp(52, 148, rise);
    if (endH - startH > 12) {
      const pts = [];
      for (let i = 0; i <= 24; i++) {
        const h = lerp(startH, endH, i / 24), hn = h / 148.0;
        const rad = lerp(34, 52, Math.sin(hn * Math.PI * 0.85)) + hn * 14;
        const ang = 1.57 - u * 4.8 - hn * Math.PI * 1.85;
        pts.push([CX + Math.cos(ang) * rad, FOOT - h + Math.sin(ang) * rad * 0.24]);
      }
      drawTaperedStream(surf, pts, 7.6 * env, 2, 4, 6, 0.70);
    }
    const rng = mulberry32(777);
    for (let s = 0; s < 8; s++) {
      const delay = rng() * 0.24;
      const su = clamp((u - delay) / Math.max(0.32, 0.92 - delay), 0, 1);
      if (su <= 0 || su >= 1) continue;
      const side = s % 2 === 0 ? 1 : -1;
      const sx = CX + side * (34 + rng() * 38) + Math.sin(su * 6 + s) * 8;
      const sy = FOOT - lerp(18, 152 + rng() * 24, outQuart(su));
      const rad = (9 + rng() * 8) * Math.sin(su * Math.PI);
      if (rad > 2.5 && sx > 12 && sx < 244 && sy > 12 && sy < 244) drawCelStar(surf, sx, sy, rad, rad * 1.22, 0, 6, 4);
    }
    return { impact: 0, energy: env * 0.7, headX: CX, headY: FOOT - 90, width: 16, maxWidth: 26, erode: fade, length: 120, head: u };
  }
};

const soupHealLeaves = {
  id: "soup_heal_leaves",
  type: "body",
  archetype: "detached",
  durationSec: 19 / FPS,
  audio: { material: "holy" },
  draw(surf, t) {
    const CX = 128, FOOT = 182, total = 19 / FPS;
    if (t < 0.05 || t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: FOOT - 80, width: 4, maxWidth: 16, erode: 1, length: 90, head: 1 };
    const u = clamp((t - 0.05) / (total - 0.06), 0, 1);
    const rng = mulberry32(832);
    for (let i = 0; i < 9; i++) {
      const delay = rng() * 0.18;
      const lu = clamp((u - delay) / Math.max(0.30, 0.96 - delay), 0, 1);
      if (lu <= 0 || lu >= 0.98) continue;
      const side = i % 2 === 0 ? 1 : -1;
      const sx = CX + side * (30 + rng() * 44) * (0.65 + 0.55 * easeOutCubic(lu)) + Math.sin(lu * 7 + i) * 7;
      const sy = FOOT - lerp(16, 156 + rng() * 26, outQuart(lu));
      const scale = Math.min(1, lu * 5.5) * (1 - smoothstep(clamp((lu - 0.65) / 0.35, 0, 1)));
      const len = (15 + rng() * 11) * scale;
      if (len > 4 && sx > 12 && sx < 244 && sy > 12 && sy < 244) {
        drawSlenderLeaf(surf, sx, sy, len, -Math.PI * 0.5 + side * (0.45 + lu * 1.4), side * 0.8, Math.cos(lu * 6 + i), 4);
      }
    }
    return { impact: 0, energy: (1 - u) * 0.5, headX: CX, headY: FOOT - 100, width: 10, maxWidth: 18, erode: u, length: 90, head: u };
  }
};

// ============================================================================
// 3. GRASS_HEDGE (扫叶大耙) — rake_gale_b (20f)
// ============================================================================
function makeSweepingGaleBody(id, cfg) {
  return {
    id,
    type: "body",
    archetype: "detached",
    durationSec: 19 / FPS,
    audio: { material: "wind" },
    draw(surf, t) {
      const CY = surf.h * 0.5 + (cfg.yOffset || 0), total = 19 / FPS;
      if (t >= total - 0.01) return { impact: 0, energy: 0, headX: cfg.endX, headY: CY, width: 4, maxWidth: 40, erode: 1, length: 120, head: 1 };
      if (t < cfg.inhaleEnd) {
        const u = clamp(t / cfg.inhaleEnd, 0, 1);
        const cx = cfg.startX - 4, rY = cfg.ry0 * lerp(0.76, 1.04, u), rX = cfg.rx0 * lerp(0.72, 1.08, u);
        const mainArc = [];
        for (let k = 0; k <= 22; k++) {
          const a = lerp(-1.26, 1.26, k / 22);
          mainArc.push([cx - rX * 0.35 + Math.cos(a) * rX + u * 16, CY + Math.sin(a) * rY]);
        }
        drawTaperedStream(surf, mainArc, lerp(6.0, 11.5, u), 2, 4, 6, 0.54, RAKE_STREAM);
        for (let j = 0; j < 2; j++) {
          const innerArc = [], scale = 0.72 - j * 0.22;
          for (let k = 0; k <= 18; k++) {
            const a = lerp(-1.12, 1.12, k / 18);
            innerArc.push([cx - rX * 0.48 - j * 10 + Math.cos(a) * rX * scale + u * 20, CY + Math.sin(a) * rY * scale]);
          }
          drawTaperedStream(surf, innerArc, lerp(3.0, 5.4, u) * (1 - j * 0.25), 2, 4, 5, 0.56, RAKE_STREAM);
        }
        return { impact: 0.3 * u, energy: 0.72, headX: cx + 24, headY: CY, width: 22, maxWidth: 40, erode: 0, length: 95, head: 0.12 };
      }
      const st = t - cfg.inhaleEnd, u = clamp(st / Math.max(0.05, total - cfg.inhaleEnd), 0, 1);
      const move = outExpo64(clamp(u * 1.25, 0, 1)) * 0.62 + u * 0.38;
      const headX = lerp(cfg.startX, cfg.endX, move);
      const swingTilt = lerp(cfg.tilt0, cfg.tilt1, easeOutCubic(clamp(u * 1.25, 0, 1)));
      const cosT = Math.cos(swingTilt), sinT = Math.sin(swingTilt);
      const grow = outQuart(clamp(u * 1.4, 0, 1));
      const fade = smoothstep(clamp((u - cfg.fadeStart) / (1 - cfg.fadeStart), 0, 1));
      const env = 1 - fade;
      if (env <= 0.04) return { impact: 0, energy: 0, headX, headY: CY, width: 2, maxWidth: 40, erode: 1, length: 120, head: 1 };
      const arcRx = lerp(cfg.rx0, cfg.rx1, grow) + u * 20;
      const arcRy = lerp(cfg.ry0, cfg.ry1, grow) + u * 18;
      const maxThick = lerp(cfg.thick0, cfg.thick1, u) * Math.pow(env, 0.68);
      const pivX = headX - arcRx, pivY = CY;
      if (u > 0.04 && u < 0.86) {
        const slipEnv = Math.sin(clamp((u - 0.04) / 0.82, 0, 1) * Math.PI);
        for (let s = 0; s < cfg.slipStreams; s++) {
          const frac = (s / Math.max(1, cfg.slipStreams - 1)) * 2 - 1;
          const lyBase = frac * arcRy * 0.88;
          const wing = Math.pow(Math.max(0.08, 1 - frac * frac * 0.72), 0.55);
          const leadLx = arcRx * wing - maxThick * 0.45;
          const trailLen = lerp(42, 92, u) * (0.75 + 0.3 * (s % 2));
          const pts = [];
          for (let k = 0; k <= 10; k++) {
            const p = k / 10;
            const lx = leadLx - trailLen * (1 - p);
            const ly = lyBase + Math.sin(p * Math.PI * 1.3 - u * 5 + s) * 6 - (1 - p) * frac * 14;
            pts.push([pivX + lx * cosT - ly * sinT, pivY + lx * sinT + ly * cosT]);
          }
          drawTaperedStream(surf, pts, cfg.slipWidth * slipEnv * (1 - fade * 0.5), 2, 3, 4, 0.80, RAKE_STREAM);
        }
      }
      const pad = Math.ceil(Math.max(arcRx, arcRy) + maxThick + 22);
      const xMin = Math.max(4, Math.floor(headX - maxThick - arcRx * 1.15 - 16));
      const xMax = Math.min(surf.w - 5, Math.ceil(headX + 20));
      const yMin = Math.max(4, Math.floor(CY - pad));
      const yMax = Math.min(surf.h - 5, Math.ceil(CY + pad));
      const revealSpan = lerp(0.76, 1.0, outQuart(clamp(u * 4.5, 0, 1)));
      for (let y = yMin; y <= yMax; y++) {
        for (let x = xMin; x <= xMax; x++) {
          const rx = x - pivX, ry = y - pivY;
          const lx = rx * cosT + ry * sinT, ly = -rx * sinT + ry * cosT;
          const ny = ly / Math.max(1, arcRy), absNy = Math.abs(ny);
          if (absNy > revealSpan) continue;
          const wing = Math.pow(Math.max(0, 1 - (absNy / revealSpan) * (absNy / revealSpan)), 0.56);
          if (wing < 0.03) continue;
          const frontX = arcRx * wing + (ny < 0 ? 7.0 : -3.0) * wing + Math.sin(ny * cfg.tines * Math.PI + u * 2.4) * cfg.scallopAmp * wing * (1 - fade * 0.45);
          const depth = frontX - lx;
          if (depth < 0) continue;
          const flowN = fbm2(lx * 0.038 - u * 5.6, ly * 0.068, cfg.seed);
          const shredN = fbm2(lx * 0.088 - u * 8.4, ly * 0.095, cfg.seed + 31);
          const chord = maxThick * (0.28 + 0.85 * Math.pow(wing, 0.70)) * (0.76 + 0.48 * flowN);
          if (depth > chord) continue;
          const dNorm = depth / Math.max(1, chord);
          const tailBreak = Math.max(0, dNorm - 0.36) * 0.82 + fade * 1.12;
          if (tailBreak > 0.15 && shredN < tailBreak * 0.80) continue;
          const channelWave = Math.cos(ny * cfg.tines * Math.PI * 1.04 - dNorm * 1.15);
          const isRidge = channelWave > 0.48;
          const isHollow = channelWave < -0.48 && dNorm > 0.28;
          if (isHollow && fade > 0.22 && shredN < 0.62) continue;
          let lv = 2;
          if (dNorm < cfg.hotRim && fade < 0.48) lv = 6;
          else if (dNorm < 0.26 || (isRidge && dNorm < 0.56 && fade < 0.60)) lv = 5;
          else if (dNorm < 0.56) lv = 4;
          else if (dNorm < 0.80) lv = 3;
          if (isHollow && dNorm < 0.72) lv = Math.max(2, lv - 1);
          surf.put(x, y, lv, cosT, sinT + ny * 0.22);
        }
      }
      const clawEnv = Math.sin(clamp(u * 1.12, 0, 1) * Math.PI) * (1 - fade * 0.35);
      if (clawEnv > 0.08) {
        for (let i = 0; i < cfg.tines; i++) {
          const frac = (i / Math.max(1, cfg.tines - 1)) * 2 - 1;
          const localY = frac * arcRy * 0.74;
          const wing = Math.pow(Math.max(0.08, 1 - frac * frac * 0.74), 0.58);
          const tipLocalX = arcRx * wing + 7;
          const len = lerp(cfg.ribbonLen0, cfg.ribbonLen1, grow) * (0.76 + 0.24 * wing) * (0.62 + 0.38 * env);
          const pts = [];
          for (let k = 0; k <= 14; k++) {
            const p = k / 14;
            const lx = tipLocalX - len * (1 - p);
            const ly = localY - Math.pow(1 - p, 1.75) * frac * 24 - Math.sin(p * Math.PI) * (frac * 8 + cfg.swoopBend);
            pts.push([pivX + lx * cosT - ly * sinT, pivY + lx * sinT + ly * cosT]);
          }
          drawTaperedStream(surf, pts, cfg.ribbonWidth * (0.76 + 0.24 * wing) * clawEnv, 2, 4, u < 0.45 ? 6 : 5, 0.78, RAKE_STREAM);
        }
      }
      if (u > 0.04 && u < 0.92) {
        const curlU = clamp((u - 0.04) / 0.88, 0, 1);
        const curlEnv = Math.sin(Math.pow(curlU, 0.52) * Math.PI);
        const topLx = arcRx * 0.22 - curlU * 14, topLy = -arcRy * 0.90 - curlU * 6;
        const botLx = arcRx * 0.16 - curlU * 16, botLy = arcRy * 0.88 + curlU * 6;
        drawWindCurl(surf, pivX + topLx * cosT - topLy * sinT, pivY + topLx * sinT + topLy * cosT, cfg.curlR * (0.65 + 0.52 * curlU), -1, -0.6 + curlU * 5.2, cfg.curlThick, curlEnv, 6);
        drawWindCurl(surf, pivX + botLx * cosT - botLy * sinT, pivY + botLx * sinT + botLy * cosT, cfg.curlR * 0.90 * (0.65 + 0.52 * curlU), 1, 0.6 - curlU * 5.2, cfg.curlThick * 0.92, curlEnv, 5);
      }
      const impact = st < 0.10 ? 1 - st / 0.10 : 0;
      return { impact, energy: clamp(env * 0.9 + impact * 0.4, 0, 1), headX, headY: CY, width: maxThick, maxWidth: cfg.thick0, erode: fade, length: arcRy * 2, head: move };
    }
  };
}

function makeDustRibbonsBody(id, cfg) {
  return {
    id,
    type: "body",
    archetype: "detached",
    durationSec: 19 / FPS,
    audio: { material: "wind" },
    draw(surf, t) {
      const CY = surf.h * 0.5, total = 19 / FPS;
      if (t < cfg.startSec || t >= total - 0.03) return { impact: 0, energy: 0, headX: surf.w * 0.5, headY: CY, width: 6, maxWidth: 16, erode: 1, length: 80, head: 1 };
      const u = clamp((t - cfg.startSec) / (total - cfg.startSec - 0.03), 0, 1);
      const fade = smoothstep(clamp((u - 0.46) / 0.54, 0, 1));
      const env = Math.min(1, u * 5.5) * (1 - fade);
      if (env < 0.06) return { impact: 0, energy: 0, headX: cfg.baseX + cfg.travel, headY: CY, width: 4, maxWidth: 16, erode: 1, length: 80, head: 1 };
      const move = outExpo64(clamp(u * 1.25, 0, 1)) * 0.62 + u * 0.38;
      const frontX = cfg.baseX + move * cfg.travel;
      for (let k = 0; k < cfg.streams; k++) {
        const side = (k / Math.max(1, cfg.streams - 1)) * 2 - 1;
        const baseY = CY + side * cfg.spreadY * 0.52;
        const pts = [];
        const len = cfg.streamLen * (0.76 + 0.32 * (1 - Math.abs(side))) * (0.58 + 0.42 * env);
        for (let i = 0; i <= 14; i++) {
          const p = i / 14;
          pts.push([frontX - len * (1 - p) - Math.abs(side) * 22, baseY + Math.sin(p * Math.PI * 1.4 - u * 5.0 + k * 1.4) * 8 * (1 - p * 0.35)]);
        }
        drawTaperedStream(surf, pts, cfg.thick * env * (0.78 + 0.28 * (1 - Math.abs(side))), 2, 4, 5, 0.74, RAKE_STREAM);
      }
      const curlEnv = Math.sin(Math.pow(u, 0.5) * Math.PI);
      if (curlEnv > 0.12) {
        drawWindCurl(surf, frontX - 52, CY + cfg.spreadY * 0.40, cfg.curlR, 1, 0.3 - u * 4.5, cfg.thick * 0.85, curlEnv, 5);
        drawWindCurl(surf, frontX - 58, CY - cfg.spreadY * 0.42, cfg.curlR * 0.88, -1, -0.4 + u * 4.5, cfg.thick * 0.78, curlEnv, 5);
      }
      return { impact: 0, energy: env * 0.45, headX: frontX, headY: CY, width: 10, maxWidth: 16, erode: fade, length: 90, head: move };
    }
  };
}

function makeRakeLeavesBody(id, cfg) {
  return {
    id,
    type: "body",
    archetype: "detached",
    durationSec: 19 / FPS,
    audio: { material: "wind" },
    draw(surf, t) {
      const CY = surf.h * 0.5, total = 19 / FPS;
      if (t < cfg.startSec || t >= total - 0.01) return { impact: 0, energy: 0, headX: surf.w * 0.5, headY: CY, width: 4, maxWidth: 12, erode: 1, length: 60, head: 1 };
      const u = clamp((t - cfg.startSec) / (total - cfg.startSec - 0.01), 0, 1);
      const rng = mulberry32(cfg.seed);
      for (let i = 0; i < cfg.count; i++) {
        const y0 = (rng() - 0.5) * cfg.spreadY;
        const x0 = cfg.baseX + (rng() - 0.45) * 40;
        const dist = cfg.travel * (0.64 + rng() * 0.56);
        const swirlAmp = 14 + rng() * 24;
        const swirlDir = rng() > 0.5 ? 1 : -1;
        const ang0 = (rng() - 0.5) * 1.6;
        const spin = swirlDir * (4.5 + rng() * 6.5);
        const len = cfg.lenMin + rng() * (cfg.lenMax - cfg.lenMin);
        const bend = (rng() > 0.5 ? 1 : -1) * (0.6 + rng() * 0.7);
        const delay = rng() * 0.14;
        const lu = clamp((u - delay) / Math.max(0.26, 1 - delay), 0, 1);
        if (lu <= 0 || lu >= 0.99) continue;
        const scale = Math.min(1, lu * 6.0) * (1 - smoothstep(clamp((lu - 0.68) / 0.32, 0, 1)));
        if (scale < 0.25) continue;
        const move = outExpo64(clamp(lu * 1.18, 0, 1)) * 0.62 + lu * 0.38;
        drawRakeLeaf(surf, x0 + dist * move, CY + y0 + swirlDir * swirlAmp * Math.sin(lu * Math.PI * 1.15) - lu * 7, len * scale, ang0 + spin * lu, bend, Math.cos(lu * 7.8 + i * 1.7), i % 3 === 0 ? 4 : 3);
      }
      if (cfg.sparkles) {
        for (let k = 0; k < cfg.sparkles; k++) {
          const su = clamp((u - 0.035 * k) / 0.34, 0, 1);
          const pop = Math.sin(su * Math.PI);
          if (pop <= 0.16) continue;
          const sx = cfg.baseX + 46 + outExpo64(clamp(u * 1.15, 0, 1)) * (cfg.travel * (0.48 + 0.16 * (k % 3)));
          const sy = CY + ((k / Math.max(1, cfg.sparkles - 1)) * 2 - 1) * cfg.spreadY * 0.44;
          drawRakeCelStar(surf, sx, sy, 12 * pop, 10 * pop);
        }
      }
      return { impact: 0, energy: (1 - u) * 0.6, headX: cfg.baseX + outExpo64(u) * cfg.travel, headY: CY, width: 8, maxWidth: 14, erode: u, length: 90, head: u };
    }
  };
}

const rakeFlashB = {
  id: "rake_flash_b",
  type: "body",
  archetype: "impact",
  durationSec: 0.10,
  audio: { material: "steel" },
  draw(surf, t) {
    const CX = 96, CY = surf.h * 0.5;
    if (t > 0.085) return { impact: 0, energy: 0, headX: CX, headY: CY, width: 4, maxWidth: 24, erode: 1, length: 60, head: 1 };
    const u = clamp(t / 0.085, 0, 1), peak = 1 - inQuad(u) * 0.45;
    const pts = [], rx = lerp(24, 58, easeOutCubic(u)), ry = lerp(68, 116, easeOutCubic(u));
    for (let i = 0; i <= 24; i++) {
      const a = lerp(-1.26, 1.26, i / 24);
      pts.push([CX - rx * 0.52 + Math.cos(a) * rx, CY + Math.sin(a) * ry]);
    }
    drawTaperedStream(surf, pts, lerp(8.0, 3.2, u) * peak, 2, 5, 6, 0.52, RAKE_STREAM);
    for (let i = 0; i < 11; i++) {
      const frac = (i / 10) * 2 - 1;
      const ang = frac * 0.90 + ((i % 2) ? 0.04 : -0.04);
      const r0 = lerp(12, 46, easeOutCubic(u)) + (i % 3) * 8;
      const len = lerp(74, 34, u) * (i % 2 === 0 ? 1.18 : 0.78);
      const ca = Math.cos(ang), sa = Math.sin(ang);
      drawTaperedStream(surf, [[CX + ca * r0, CY + sa * r0 * 1.12], [CX + ca * (r0 + len * 0.5), CY + sa * (r0 + len * 0.5) * 1.12 - frac * 5], [CX + ca * (r0 + len), CY + sa * (r0 + len) * 1.12]], (i % 2 === 0 ? 3.8 : 2.1) * peak, 2, 5, 6, 0.76, RAKE_STREAM);
    }
    return { impact: peak, energy: peak, headX: CX + 22 * u, headY: CY, width: 20, maxWidth: 32, erode: u, length: 90, head: u };
  }
};

// ============================================================================
// 4. RADISH_DECOY (弹弓稻草人) — straw_drop_b (18f) + straw_hit_b (14f)
// ============================================================================
const strawDropBurst = {
  id: "straw_drop_burst",
  type: "body",
  archetype: "detached",
  durationSec: 17 / FPS,
  audio: { material: "wood" },
  draw(surf, t) {
    const CX = 128, FOOT = 176, total = 17 / FPS;
    if (t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: FOOT, width: 6, maxWidth: 40, erode: 1, length: 90, head: 1 };
    const u = clamp(t / total, 0, 1);
    if (t < 0.09) {
      const du = clamp(t / 0.09, 0, 1);
      for (const side of [-1, 0, 1]) {
        const x = CX + side * lerp(18, 8, du);
        const yTop = lerp(18, 72, du) + Math.abs(side) * 14, yBot = lerp(110, FOOT + 4, outQuart(du));
        drawTaperedStream(surf, [[x, yTop], [x + side * 3, (yTop + yBot) * 0.5], [x, yBot]], (side === 0 ? 7.5 : 4.2) * (1 - du * 0.35), 2, 4, 6, 0.78, FINAL3_STREAM);
      }
      if (du > 0.45) {
        const pop = (du - 0.45) / 0.55;
        drawCelStar(surf, CX, FOOT - 4, 42 * pop, 20 * pop, 0, 6, 4);
      }
    }
    if (t >= 0.045) {
      const lu = clamp((t - 0.045) / (total - 0.055), 0, 1);
      const fade = smoothstep(clamp((lu - 0.42) / 0.58, 0, 1)), env = 1 - fade;
      if (lu < 0.72) {
        const ru = lu / 0.72, rx = lerp(18, 84, easeOutCubic(ru)), ry = rx * 0.36;
        const pts = [];
        for (let i = 0; i <= 30; i++) { const a = (i / 30) * Math.PI * 2; pts.push([CX + Math.cos(a) * rx, FOOT + Math.sin(a) * ry]); }
        drawTaperedStream(surf, pts, lerp(9.0, 1.8, ru) * env, 2, 4, 6, 0.5, FINAL3_STREAM);
      }
      for (const side of [-1, 1]) {
        const reach = lerp(24, 96, outExpo74(clamp(lu * 1.25, 0, 1))), curlPts = [];
        for (let i = 0; i <= 16; i++) {
          const p = i / 16;
          curlPts.push([CX + side * (16 + p * reach), FOOT + 4 - Math.sin(p * Math.PI * 0.92) * (34 + 18 * lu) - Math.pow(p, 2.2) * 18]);
        }
        drawTaperedStream(surf, curlPts, lerp(11.5, 3.0, lu) * env, 2, 4, 5, 0.62, FINAL3_STREAM);
      }
      if (lu < 0.16) {
        const fu = 1 - lu / 0.16;
        drawCelStar(surf, CX, FOOT - 6, 56 * fu, 28 * fu, 0, 6, 5);
      }
    }
    return { impact: (t >= 0.045 && t < 0.14) ? 1 - (t - 0.045) / 0.095 : 0, energy: clamp(1 - u, 0, 1), headX: CX, headY: FOOT, width: 24, maxWidth: 42, erode: u, length: 110, head: u };
  }
};

const strawDropStalks = {
  id: "straw_drop_stalks",
  type: "body",
  archetype: "detached",
  durationSec: 17 / FPS,
  audio: { material: "wood" },
  draw(surf, t) {
    const CX = 128, FOOT = 172, total = 17 / FPS;
    if (t < 0.045 || t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: FOOT, width: 6, maxWidth: 16, erode: 1, length: 80, head: 1 };
    const u = clamp((t - 0.045) / (total - 0.055), 0, 1);
    const fade = smoothstep(clamp((u - 0.56) / 0.44, 0, 1));
    const rng = mulberry32(512);
    for (let i = 0; i < 12; i++) {
      const side = i % 2 === 0 ? 1 : -1;
      const px = CX + side * (32 + rng() * 68) * easeOutCubic(u);
      const py = FOOT - 6 - (58 + rng() * 68) * Math.sin(clamp(u * 1.12, 0, 1) * Math.PI * 0.62) + u * u * 54;
      const ang = (rng() - 0.5) * 2.5 + side * (5.2 + rng() * 4.5) * u;
      const len = (18 + rng() * 14) * (1 - fade * 0.72);
      if (len > 4 && px > 12 && px < 244 && py > 12 && py < 244) {
        const ca = Math.cos(ang), sa = Math.sin(ang);
        drawTaperedStream(surf, [[px - ca * len * 0.5, py - sa * len * 0.5], [px, py - 1.5], [px + ca * len * 0.5, py + sa * len * 0.5]], 3.2 * (1 - fade * 0.5), 2, 4, 6, 0.5, FINAL3_STREAM);
      }
    }
    return { impact: 0, energy: (1 - u) * 0.6, headX: CX, headY: FOOT - 30, width: 12, maxWidth: 20, erode: fade, length: 90, head: u };
  }
};

const strawShotHit = {
  id: "straw_shot_hit",
  type: "body",
  archetype: "impact",
  durationSec: 13 / FPS,
  audio: { material: "glass" },
  draw(surf, t) {
    const CX = 128, CY = 128, total = 13 / FPS;
    if (t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: CY, width: 4, maxWidth: 24, erode: 1, length: 60, head: 1 };
    const u = clamp(t / total, 0, 1), pop = outExpo74(clamp(u * 4.5, 0, 1));
    const fade = smoothstep(clamp((u - 0.30) / 0.70, 0, 1)), env = 1 - fade;
    if (u < 0.42) {
      const fu = 1 - u / 0.42;
      drawCelStar(surf, CX, CY, lerp(28, 72, pop) * fu, lerp(22, 58, pop) * fu, 0.25, 6, 4);
    }
    if (u < 0.72) {
      const ru = u / 0.72, rad = lerp(12, 62, easeOutCubic(ru)), pts = [];
      for (let i = 0; i <= 24; i++) { const a = (i / 24) * Math.PI * 2; pts.push([CX + Math.cos(a) * rad, CY + Math.sin(a) * rad]); }
      drawTaperedStream(surf, pts, lerp(7.0, 1.5, ru) * env, 2, 4, 6, 0.5, FINAL3_STREAM);
    }
    for (let k = 0; k < 6; k++) {
      const a = (k / 6) * Math.PI * 2 + 0.35, r0 = lerp(8, 42, easeOutCubic(u));
      const len = lerp(38, 10, fade) * (k % 2 === 0 ? 1.15 : 0.78), ca = Math.cos(a), sa = Math.sin(a);
      drawTaperedStream(surf, [[CX + ca * r0, CY + sa * r0], [CX + ca * (r0 + len * 0.5), CY + sa * (r0 + len * 0.5)], [CX + ca * (r0 + len), CY + sa * (r0 + len)]], lerp(5.8, 1.5, u) * env, 2, 4, 6, 0.38, FINAL3_STREAM);
    }
    return { impact: u < 0.16 ? 1 - u / 0.16 : 0, energy: env, headX: CX, headY: CY, width: 20, maxWidth: 32, erode: fade, length: 80, head: pop };
  }
};

// ============================================================================
// 5. BEAN_BOMB (开工鼓) — drum_aura_b (20f) + drum_volley_b (16f)
// ============================================================================
const drumAuraFlame = {
  id: "drum_aura_flame",
  type: "body",
  archetype: "detached",
  durationSec: 19 / FPS,
  audio: { material: "flame" },
  draw(surf, t) {
    const CX = 128, FOOT = 188, total = 19 / FPS;
    if (t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: FOOT - 60, width: 8, maxWidth: 44, erode: 1, length: 140, head: 1 };
    const u = clamp(t / total, 0, 1);
    const beat1 = Math.sin(clamp(u / 0.36, 0, 1) * Math.PI);
    const beat2 = Math.sin(clamp((u - 0.22) / 0.56, 0, 1) * Math.PI);
    const pulse = Math.max(beat1, beat2 * 0.92);
    const fade = smoothstep(clamp((u - 0.58) / 0.42, 0, 1));
    const env = (1 - fade) * (0.42 + 0.58 * pulse);
    for (let b = 0; b < 2; b++) {
      const bu = clamp((u - b * 0.22) / 0.42, 0, 1);
      if (bu <= 0 || bu >= 1) continue;
      const rx = lerp(18, 72 - b * 8, easeOutCubic(bu)), ry = rx * 0.34, pts = [];
      for (let i = 0; i <= 28; i++) { const a = (i / 28) * Math.PI * 2; pts.push([CX + Math.cos(a) * rx, FOOT + Math.sin(a) * ry]); }
      drawTaperedStream(surf, pts, lerp(8.5, 2.0, bu) * (1 - bu * 0.5), 2, 4, 6, 0.5);
    }
    if (u < 0.22 || (u > 0.24 && u < 0.40)) {
      const fLocal = u < 0.22 ? u / 0.22 : (u - 0.24) / 0.16, fPop = Math.sin(fLocal * Math.PI);
      for (const side of [-1, 1]) {
        for (let k = 0; k < 2; k++) {
          const spread = 32 + k * 22;
          drawTaperedStream(surf, [[CX + side * (spread * 0.72), FOOT + 2], [CX + side * (spread * 1.28), FOOT - 62 - k * 12], [CX + side * (spread * 0.96), FOOT - lerp(108, 166, easeOutCubic(fLocal)) + k * 14]], (6.4 - k * 1.4) * fPop, 2, 4, 6, 0.58);
        }
      }
    }
    for (let w = 0; w < 6; w++) {
      const side = w % 2 === 0 ? -1 : 1, tier = Math.floor(w / 2);
      const spreadX = (24 + tier * 20) * (0.85 + 0.22 * pulse);
      const height = (144 - tier * 24) * (0.55 + 0.55 * pulse) * (1 - fade * 0.35);
      const pts = [];
      for (let i = 0; i <= 16; i++) {
        const p = i / 16;
        const wave = Math.sin(p * Math.PI * 1.4 - u * 12 + w * 1.3) * (6 + tier * 3) * p;
        pts.push([CX + side * (spreadX * (0.62 + 0.52 * Math.sin(p * Math.PI * 0.72))) + wave, FOOT - p * height - u * 12]);
      }
      drawFlameTongue(surf, pts, (13.5 - tier * 2.5) * env, 2, 4, tier === 0 ? 6 : 5);
    }
    const rng = mulberry32(551);
    for (let s = 0; s < 10; s++) {
      const delay = rng() * 0.25, su = clamp((u - delay) / Math.max(0.28, 0.90 - delay), 0, 1);
      if (su <= 0 || su >= 1) continue;
      const side = s % 2 === 0 ? 1 : -1;
      const sx = CX + side * (20 + rng() * 52) + Math.sin(su * 8 + s) * 8;
      const sy = FOOT - lerp(12, 162 + rng() * 24, outQuart(su));
      const pop = Math.sin(su * Math.PI);
      if (pop > 0.2 && sx > 10 && sx < 246 && sy > 10 && sy < 246) drawCelStar(surf, sx, sy, 9 * pop, 12 * pop, 0, 6, 4);
    }
    return { impact: (u < 0.14 || (u > 0.24 && u < 0.34)) ? 0.9 : 0, energy: env, headX: CX, headY: FOOT - 82, width: 32, maxWidth: 48, erode: fade, length: 150, head: pulse };
  }
};

const drumAuraGold = {
  id: "drum_aura_gold",
  type: "body",
  archetype: "detached",
  durationSec: 19 / FPS,
  audio: { material: "flame" },
  draw(surf, t) {
    const CX = 128, FOOT = 186, total = 19 / FPS;
    if (t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: FOOT - 70, width: 6, maxWidth: 24, erode: 1, length: 120, head: 1 };
    const u = clamp(t / total, 0, 1);
    const pulse = Math.max(Math.sin(clamp(u / 0.34, 0, 1) * Math.PI), Math.sin(clamp((u - 0.22) / 0.54, 0, 1) * Math.PI) * 0.95);
    const fade = smoothstep(clamp((u - 0.56) / 0.44, 0, 1));
    const env = (1 - fade) * (0.35 + 0.65 * pulse);
    for (let c = 0; c < 2; c++) {
      const cu = clamp((u - c * 0.20) / 0.56, 0, 1);
      if (cu <= 0 || cu >= 1) continue;
      const cPop = Math.sin(cu * Math.PI), cy = FOOT - lerp(44, 152, outQuart(cu)) - c * 14, span = lerp(34, 52, cu);
      drawTaperedStream(surf, [[CX - span, cy + 16], [CX, cy - 10], [CX + span, cy + 16]], 7.6 * cPop, 2, 5, 6, 0.5);
    }
    for (const side of [-1, 1]) {
      const pts = [], h = 118 * (0.55 + 0.5 * pulse) * (1 - fade * 0.35);
      for (let i = 0; i <= 14; i++) {
        const p = i / 14;
        pts.push([CX + side * (22 + Math.sin(p * Math.PI) * 20) + Math.sin(p * 5 - u * 14) * 4, FOOT - p * h - u * 10]);
      }
      drawFlameTongue(surf, pts, 8.2 * env, 3, 5, 6);
    }
    return { impact: 0, energy: env * 0.8, headX: CX, headY: FOOT - 86, width: 18, maxWidth: 28, erode: fade, length: 120, head: pulse };
  }
};

const drumVolleyHit = {
  id: "drum_volley_hit",
  type: "body",
  archetype: "impact",
  durationSec: 15 / FPS,
  audio: { material: "glass" },
  draw(surf, t) {
    const CX = 128, CY = 128, total = 15 / FPS;
    if (t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: CY, width: 4, maxWidth: 28, erode: 1, length: 70, head: 1 };
    const u = clamp(t / total, 0, 1), pop = outExpo72(clamp(u * 4.2, 0, 1));
    const fade = smoothstep(clamp((u - 0.32) / 0.68, 0, 1)), env = 1 - fade;
    if (u < 0.45) {
      const fu = 1 - u / 0.45;
      drawCelStar(surf, CX, CY, lerp(28, 76, pop) * fu, lerp(22, 62, pop) * fu, 0.35, 6, 4);
      drawCelStar(surf, CX, CY, lerp(18, 48, pop) * fu, lerp(18, 48, pop) * fu, -0.42, 6, 5);
    }
    if (u < 0.70) {
      const ru = u / 0.70, rad = lerp(14, 68, easeOutCubic(ru)), pts = [];
      for (let i = 0; i <= 28; i++) { const a = (i / 28) * Math.PI * 2; pts.push([CX + Math.cos(a) * rad, CY + Math.sin(a) * rad * 0.88]); }
      drawTaperedStream(surf, pts, lerp(7.2, 1.5, ru) * env, 2, 4, 6, 0.5);
    }
    for (let k = 0; k < 8; k++) {
      const a = (k / 8) * Math.PI * 2 + 0.18, r0 = lerp(8, 44, easeOutCubic(u));
      const len = lerp(46, 12, fade) * (k % 2 === 0 ? 1.18 : 0.78), ca = Math.cos(a), sa = Math.sin(a);
      drawTaperedStream(surf, [[CX + ca * r0, CY + sa * r0], [CX + ca * (r0 + len * 0.5), CY + sa * (r0 + len * 0.5)], [CX + ca * (r0 + len), CY + sa * (r0 + len)]], lerp(6.4, 1.6, u) * env, 2, 4, 6, 0.35);
    }
    return { impact: u < 0.16 ? 1 - u / 0.16 : 0, energy: env, headX: CX, headY: CY, width: 24, maxWidth: 36, erode: fade, length: 90, head: pop };
  }
};

// ============================================================================
// 6. QUIET_WHISTLE (收声哨) — quiet_snap_b (18f)
// ============================================================================
const quietSnapBlades = {
  id: "quiet_snap_blades",
  type: "body",
  archetype: "impact",
  durationSec: 17 / FPS,
  audio: { material: "glass" },
  draw(surf, t) {
    const CX = 128, CY = 124, total = 17 / FPS;
    if (t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: CY, width: 4, maxWidth: 36, erode: 1, length: 90, head: 1 };
    const u = clamp(t / total, 0, 1);
    if (t < 0.14) {
      const cu = clamp(t / 0.10, 0, 1), snap = 1 - Math.pow(1 - cu, 3);
      const fadeIn = t > 0.10 ? 1 - (t - 0.10) / 0.04 : 1.0, gap = lerp(74, 8, snap);
      for (const side of [-1, 1]) {
        const pts = [], rx = lerp(34, 48, snap), ry = lerp(68, 54, snap);
        for (let i = 0; i <= 18; i++) { const a = lerp(-1.28, 1.28, i / 18); pts.push([CX + side * (gap + (1 - Math.cos(a)) * rx * 0.65), CY + Math.sin(a) * ry]); }
        drawTaperedStream(surf, pts, lerp(12.0, 7.0, snap) * fadeIn, 2, 4, 6, 0.50, FINAL3_STREAM);
        const pts2 = [];
        for (let i = 0; i <= 14; i++) { const a = lerp(-1.05, 1.05, i / 14); pts2.push([CX + side * (gap + 18 + (1 - Math.cos(a)) * 32), CY + Math.sin(a) * 44]); }
        drawTaperedStream(surf, pts2, 5.2 * fadeIn, 2, 3, 5, 0.50, FINAL3_STREAM);
      }
    }
    if (t >= 0.075) {
      const su = clamp((t - 0.075) / (total - 0.085), 0, 1);
      const pop = outExpo74(clamp(su * 5.0, 0, 1));
      const fade = smoothstep(clamp((su - 0.36) / 0.64, 0, 1)), env = 1 - fade;
      const slashLen = lerp(32, 92, pop) * (1 - fade * 0.25), slashAng = -0.68;
      const ca = Math.cos(slashAng), sa = Math.sin(slashAng);
      drawTaperedStream(surf, [[CX - ca * slashLen, CY - sa * slashLen], [CX, CY], [CX + ca * slashLen, CY + sa * slashLen]], lerp(13.0, 2.2, su) * env, 2, 4, 6, 0.50, FINAL3_STREAM);
      if (su < 0.22) {
        const fu = 1 - su / 0.22;
        drawCelStar(surf, CX, CY, 62 * fu, 24 * fu, slashAng, 6, 5);
        drawCelStar(surf, CX, CY, 42 * fu, 16 * fu, slashAng + Math.PI * 0.5, 6, 4);
      }
      const rng = mulberry32(606);
      for (let k = 0; k < 10; k++) {
        const a = (k / 10) * Math.PI * 2 + (rng() - 0.5) * 0.28;
        const dist = 14 + easeOutCubic(su) * (48 + rng() * 58);
        const px = CX + Math.cos(a) * dist, py = CY + Math.sin(a) * dist * 0.86;
        const sLen = (16 + rng() * 14) * (1 - fade * 0.82), sWid = sLen * (0.34 + rng() * 0.16);
        if (sLen > 3.5 && px > 10 && px < 246 && py > 10 && py < 246) {
          drawShard(surf, px, py, sLen, sWid, a + su * (k % 2 === 0 ? 2.4 : -2.4), 6, 4);
        }
      }
      if (su < 0.78) {
        const ru = su / 0.78, rad = lerp(22, 54, easeOutCubic(ru));
        for (const half of [0, 1]) {
          const pts = [], a0 = slashAng + (half === 0 ? 0.24 : Math.PI + 0.24), a1 = slashAng + (half === 0 ? Math.PI - 0.24 : Math.PI * 2 - 0.24);
          const sep = (half === 0 ? 1 : -1) * ru * 7.0;
          for (let i = 0; i <= 18; i++) { const a = lerp(a0, a1, i / 18); pts.push([CX - sa * sep + Math.cos(a) * rad, CY + ca * sep + Math.sin(a) * rad]); }
          drawTaperedStream(surf, pts, lerp(6.2, 1.8, ru) * env, 2, 4, 5, 0.5, FINAL3_STREAM);
        }
      }
    }
    return { impact: (t >= 0.075 && t < 0.18) ? 1 - (t - 0.075) / 0.105 : 0, energy: clamp(1 - u, 0, 1), headX: CX, headY: CY, width: 22, maxWidth: 36, erode: u, length: 110, head: u };
  }
};

// ============================================================================
// 7. STORE_BOLT (应急修补) — repair_mend_b (18f)
// ============================================================================
const repairClampGold = {
  id: "repair_clamp_gold",
  type: "body",
  archetype: "detached",
  durationSec: 17 / FPS,
  audio: { material: "wood" },
  draw(surf, t) {
    const CX = 128, CY = 140, total = 17 / FPS;
    if (t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: CY, width: 6, maxWidth: 28, erode: 1, length: 90, head: 1 };
    const u = clamp(t / total, 0, 1);
    const fade = smoothstep(clamp((u - 0.50) / 0.50, 0, 1)), env = 1 - fade;
    if (u < 0.78) {
      const hug = outExpo74(clamp((u + 0.08) / 0.48, 0, 1));
      const cEnv = Math.sin(clamp((u + 0.08) / 0.86, 0, 1) * Math.PI);
      const radX = lerp(92, 54, hug), radY = lerp(68, 44, hug);
      for (const side of [-1, 1]) {
        const pts = [];
        for (let i = 0; i <= 18; i++) { const a = lerp(-0.95, 0.95, i / 18); pts.push([CX + side * Math.cos(a) * radX, CY + Math.sin(a) * radY]); }
        drawTaperedStream(surf, pts, lerp(8.5, 4.0, u) * cEnv, 2, 4, 6, 0.50, FINAL3_STREAM);
      }
    }
    for (const c of [{ t0: 0.02, x: CX - 42, y: CY - 14, r: 30 }, { t0: 0.14, x: CX + 40, y: CY - 22, r: 34 }, { t0: 0.25, x: CX + 4, y: CY - 54, r: 22 }]) {
      const cu = clamp((t - c.t0) / 0.26, 0, 1);
      if (cu <= 0 || cu >= 1) continue;
      const pop = Math.sin(Math.pow(cu, 0.42) * Math.PI);
      drawCelStar(surf, c.x, c.y, c.r * pop, c.r * 1.15 * pop, 0, 6, 4);
      if (cu < 0.65) {
        const ru = cu / 0.65, rr = lerp(6, c.r * 0.78, easeOutCubic(ru)), pts = [];
        for (let i = 0; i <= 16; i++) { const a = (i / 16) * Math.PI * 2; pts.push([c.x + Math.cos(a) * rr, c.y + Math.sin(a) * rr]); }
        drawTaperedStream(surf, pts, 3.4 * (1 - ru), 2, 4, 6, 0.5, FINAL3_STREAM);
      }
    }
    return { impact: u < 0.15 ? 1 - u / 0.15 : 0, energy: env, headX: CX, headY: CY, width: 18, maxWidth: 28, erode: fade, length: 95, head: u };
  }
};

const repairSproutLift = {
  id: "repair_sprout_lift",
  type: "body",
  archetype: "detached",
  durationSec: 17 / FPS,
  audio: { material: "holy" },
  draw(surf, t) {
    const CX = 128, BASE = 176, total = 17 / FPS;
    if (t < 0.05 || t >= total - 0.01) return { impact: 0, energy: 0, headX: CX, headY: BASE - 30, width: 6, maxWidth: 20, erode: 1, length: 80, head: 1 };
    const u = clamp((t - 0.05) / (total - 0.06), 0, 1);
    const fade = smoothstep(clamp((u - 0.52) / 0.48, 0, 1)), env = 1 - fade;
    const rx = lerp(38, 60, easeOutCubic(u)), ry = rx * 0.34, ringY = lerp(BASE, BASE - 44, outQuart(u)), pts = [];
    for (let i = 0; i <= 28; i++) { const a = (i / 28) * Math.PI * 2; pts.push([CX + Math.cos(a) * rx, ringY + Math.sin(a) * ry]); }
    drawTaperedStream(surf, pts, 5.4 * env, 2, 4, 6, 0.5, FINAL3_STREAM);
    const rng = mulberry32(717);
    for (let i = 0; i < 6; i++) {
      const delay = rng() * 0.16, lu = clamp((u - delay) / Math.max(0.32, 0.94 - delay), 0, 1);
      if (lu <= 0 || lu >= 0.98) continue;
      const side = i % 2 === 0 ? 1 : -1;
      const lx = CX + side * (36 + rng() * 28) + Math.sin(lu * 6 + i) * 5;
      const ly = BASE - lerp(12, 92 + rng() * 22, outQuart(lu));
      const scale = Math.sin(lu * Math.PI);
      if (scale > 0.22) drawSlenderLeaf(surf, lx, ly, (14 + rng() * 7) * scale, -Math.PI * 0.5 + side * 0.6, side * 0.7, Math.cos(lu * 5 + i), 4, 0.22, 10, 2.4, 0.82, 0.16);
    }
    return { impact: 0, energy: env * 0.6, headX: CX, headY: ringY, width: 14, maxWidth: 22, erode: fade, length: 90, head: u };
  }
};

// ============================================================================
// Storybook Cel Palettes (distinct hue identity for every skill)
// ============================================================================
const PALETTES = [
  { id: "caramel_blaze",  colors: ["#522314", "#993d1c", "#db6524", "#f59d36", "#ffd86b", "#fff7cc", "#ffffff"] },
  { id: "roast_spark",    colors: ["#633015", "#b35820", "#eb932e", "#ffc852", "#ffea94", "#fffce0", "#ffffff"] },
  { id: "emerald_spring", colors: ["#1c4f38", "#2d8254", "#4bbf73", "#88e68c", "#d0f9b4", "#fbffe8", "#ffffff"] },
  { id: "honey_broth",    colors: ["#663b14", "#ad6920", "#e6a432", "#ffd25c", "#ffec9e", "#fffbe0", "#ffffff"] },
  { id: "sprout_leaf",    colors: ["#215230", "#398548", "#61bf5e", "#9ce676", "#d9fa9e", "#faffdc", "#ffffff"] },
  { id: "jade_gale",      colors: ["#215238", "#327d50", "#4db369", "#83d97c", "#ccf29b", "#fffce0", "#ffffff"] },
  { id: "golden_gust",    colors: ["#663314", "#a8521c", "#de7f24", "#f7b53b", "#ffe078", "#fff9d4", "#ffffff"] },
  { id: "warm_dust",      colors: ["#876243", "#b08860", "#d4ae7e", "#ebd0a0", "#f7e6c1", "#fff7e0", "#fffdf5"] },
  { id: "autumn_leaf",    colors: ["#5e2d16", "#a1461d", "#de7026", "#f5a638", "#ffd566", "#fff4c2", "#fffdf0"] },
  { id: "fresh_leaf",     colors: ["#225233", "#38804a", "#5eb55b", "#92db6e", "#cff294", "#f7ffd4", "#ffffff"] },
  { id: "anime_flash",    colors: ["#224d36", "#398253", "#6ec775", "#bef096", "#f4facc", "#fffef0", "#ffffff"] },
  { id: "straw_dust",     colors: ["#5e3b1f", "#996436", "#cc914b", "#ebb967", "#fce096", "#fff8d6", "#ffffff"] },
  { id: "hay_gold",       colors: ["#633616", "#ab6122", "#e09430", "#f7c448", "#ffe68a", "#fffbd4", "#ffffff"] },
  { id: "pebble_amber",   colors: ["#592814", "#a3491d", "#de782a", "#f7b03e", "#ffe282", "#fffbd6", "#ffffff"] },
  { id: "crimson_drum",   colors: ["#4f121b", "#991f28", "#d63333", "#f26144", "#ffa857", "#fff0ba", "#ffffff"] },
  { id: "drum_gold",      colors: ["#693512", "#b5611a", "#eb9928", "#ffcf48", "#ffec8c", "#fffce0", "#ffffff"] },
  { id: "sonic_indigo",   colors: ["#291b42", "#4c3278", "#7954b3", "#ad83e0", "#d9c2fa", "#f5f4ff", "#ffffff"] },
  { id: "timber_gold",    colors: ["#5c3317", "#9c5922", "#d68c32", "#f5be4c", "#ffe68c", "#fffbd6", "#ffffff"] },
  { id: "mend_sprout",    colors: ["#1e4f32", "#31804b", "#57ba65", "#94e37b", "#d6f9a6", "#faffde", "#ffffff"] }
];

const BODIES = [
  cartChargeShell, cartChargeSparks, cartImpactStar,
  soupHealBase, soupHealGoldAccents, soupHealLeaves,
  rakeFlashB,
  makeSweepingGaleBody("rake_gale_b_primary", {
    seed: 404, inhaleEnd: 0.044, fadeStart: 0.48, startX: 44, endX: 242, tilt0: -0.32, tilt1: 0.10,
    rx0: 46, rx1: 88, ry0: 76, ry1: 118, thick0: 70, thick1: 22, hotRim: 0.10, tines: 5, scallopAmp: 11.5,
    ribbonLen0: 84, ribbonLen1: 144, ribbonWidth: 5.2, swoopBend: 11, slipStreams: 7, slipWidth: 3.5, curlR: 25, curlThick: 5.5
  }),
  makeSweepingGaleBody("rake_gale_b_gold", {
    seed: 505, inhaleEnd: 0.03, fadeStart: 0.44, startX: 52, endX: 236, tilt0: 0.28, tilt1: -0.08, yOffset: 4,
    rx0: 36, rx1: 72, ry0: 62, ry1: 102, thick0: 42, thick1: 13, hotRim: 0.09, tines: 5, scallopAmp: 9.0,
    ribbonLen0: 76, ribbonLen1: 128, ribbonWidth: 4.1, swoopBend: -10, slipStreams: 5, slipWidth: 2.8, curlR: 20, curlThick: 4.4
  }),
  makeDustRibbonsBody("rake_dust_b", { seed: 606, startSec: 0.04, baseX: 38, travel: 194, spreadY: 168, streams: 6, streamLen: 120, thick: 4.0, curlR: 18 }),
  makeRakeLeavesBody("rake_leaves_b_green", { seed: 707, startSec: 0.04, baseX: 40, travel: 204, spreadY: 188, count: 11, lenMin: 18, lenMax: 29, sparkles: 0 }),
  makeRakeLeavesBody("rake_leaves_b_gold", { seed: 723, startSec: 0.05, baseX: 36, travel: 210, spreadY: 194, count: 12, lenMin: 17, lenMax: 28, sparkles: 6 }),
  strawDropBurst, strawDropStalks, strawShotHit,
  drumAuraFlame, drumAuraGold, drumVolleyHit,
  quietSnapBlades,
  repairClampGold, repairSproutLift
];

const registry = createRegistry(PALETTES, BODIES);

const PROJECTS = [
  {
    name: "cart_charge_b", frames: 16, cols: 4, rows: 4, tailFade: false,
    proj: {
      id: "cart_charge_b", stage: { width: W, height: H }, clip: { frameCount: 16, fps: FPS },
      layers: [
        { id: "cart_shell", kind: "body", bodyId: "cart_charge_shell", paletteId: "caramel_blaze", frameStart: 0, seed: 11, traits: [{ instanceId: "cc_e", traitId: "fbm_erosion", params: { bite: 0.14, scale: 0.10 } }] },
        { id: "cart_sparks", kind: "body", bodyId: "cart_charge_sparks", paletteId: "roast_spark", frameStart: 0, seed: 22, traits: [] }
      ]
    }
  },
  {
    name: "cart_impact_b", frames: 16, cols: 4, rows: 4, tailFade: true,
    proj: {
      id: "cart_impact_b", stage: { width: W, height: H }, clip: { frameCount: 16, fps: FPS },
      layers: [
        { id: "impact_main", kind: "body", bodyId: "cart_impact_star", paletteId: "caramel_blaze", frameStart: 0, seed: 33, traits: [{ instanceId: "ci_e", traitId: "fbm_erosion", params: { bite: 0.16, scale: 0.11 } }] }
      ]
    }
  },
  {
    name: "soup_heal_b", frames: 20, cols: 5, rows: 4, tailFade: true,
    proj: {
      id: "soup_heal_b", stage: { width: W, height: H }, clip: { frameCount: 20, fps: FPS },
      layers: [
        { id: "soup_emerald", kind: "body", bodyId: "soup_heal_base", paletteId: "emerald_spring", frameStart: 0, seed: 44, traits: [{ instanceId: "se_e", traitId: "fbm_erosion", params: { bite: 0.14, scale: 0.10 } }] },
        { id: "soup_gold", kind: "body", bodyId: "soup_heal_gold_accents", paletteId: "honey_broth", frameStart: 0, seed: 55, traits: [] },
        { id: "soup_leaves", kind: "body", bodyId: "soup_heal_leaves", paletteId: "sprout_leaf", frameStart: 0, seed: 66, traits: [] }
      ]
    }
  },
  {
    name: "rake_gale_b", frames: 20, cols: 5, rows: 4, tailFade: true,
    proj: {
      id: "rake_gale_b", stage: { width: W, height: H }, clip: { frameCount: 20, fps: FPS },
      layers: [
        { id: "dust_b", kind: "body", bodyId: "rake_dust_b", paletteId: "warm_dust", frameStart: 0, seed: 121, traits: [] },
        { id: "main_gale_b", kind: "body", bodyId: "rake_gale_b_primary", paletteId: "jade_gale", frameStart: 0, seed: 142, traits: [{ instanceId: "gb_erode", traitId: "fbm_erosion", params: { bite: 0.16, scale: 0.09 } }] },
        { id: "gold_wave_b", kind: "body", bodyId: "rake_gale_b_gold", paletteId: "golden_gust", frameStart: 2, seed: 163, traits: [{ instanceId: "gg_erode", traitId: "fbm_erosion", params: { bite: 0.18, scale: 0.10 } }] },
        { id: "flash_b", kind: "body", bodyId: "rake_flash_b", paletteId: "anime_flash", frameStart: 1, seed: 184, traits: [] },
        { id: "leaves_b_green", kind: "body", bodyId: "rake_leaves_b_green", paletteId: "fresh_leaf", frameStart: 0, seed: 205, traits: [] },
        { id: "leaves_b_gold", kind: "body", bodyId: "rake_leaves_b_gold", paletteId: "autumn_leaf", frameStart: 0, seed: 217, traits: [] }
      ]
    }
  },
  {
    name: "straw_drop_b", frames: 18, cols: 6, rows: 3, tailFade: true,
    proj: {
      id: "straw_drop_b", stage: { width: W, height: H }, clip: { frameCount: 18, fps: FPS },
      layers: [
        { id: "drop_dust", kind: "body", bodyId: "straw_drop_burst", paletteId: "straw_dust", frameStart: 0, seed: 11, traits: [{ instanceId: "sd_e", traitId: "fbm_erosion", params: { bite: 0.14, scale: 0.10 } }] },
        { id: "drop_hay", kind: "body", bodyId: "straw_drop_stalks", paletteId: "hay_gold", frameStart: 0, seed: 22, traits: [] }
      ]
    }
  },
  {
    name: "straw_hit_b", frames: 14, cols: 7, rows: 2, tailFade: true,
    proj: {
      id: "straw_hit_b", stage: { width: W, height: H }, clip: { frameCount: 14, fps: FPS },
      layers: [
        { id: "hit_amber", kind: "body", bodyId: "straw_shot_hit", paletteId: "pebble_amber", frameStart: 0, seed: 33, traits: [{ instanceId: "sh_e", traitId: "fbm_erosion", params: { bite: 0.14, scale: 0.11 } }] }
      ]
    }
  },
  {
    name: "drum_aura_b", frames: 20, cols: 5, rows: 4, tailFade: true,
    proj: {
      id: "drum_aura_b", stage: { width: W, height: H }, clip: { frameCount: 20, fps: FPS },
      layers: [
        { id: "drum_crimson", kind: "body", bodyId: "drum_aura_flame", paletteId: "crimson_drum", frameStart: 0, seed: 77, traits: [{ instanceId: "dc_e", traitId: "fbm_erosion", params: { bite: 0.16, scale: 0.10 } }] },
        { id: "drum_gold_layer", kind: "body", bodyId: "drum_aura_gold", paletteId: "drum_gold", frameStart: 0, seed: 88, traits: [] }
      ]
    }
  },
  {
    name: "drum_volley_b", frames: 16, cols: 4, rows: 4, tailFade: true,
    proj: {
      id: "drum_volley_b", stage: { width: W, height: H }, clip: { frameCount: 16, fps: FPS },
      layers: [
        { id: "volley_burst", kind: "body", bodyId: "drum_volley_hit", paletteId: "drum_gold", frameStart: 0, seed: 99, traits: [{ instanceId: "dv_e", traitId: "fbm_erosion", params: { bite: 0.14, scale: 0.11 } }] }
      ]
    }
  },
  {
    name: "quiet_snap_b", frames: 18, cols: 6, rows: 3, tailFade: true,
    proj: {
      id: "quiet_snap_b", stage: { width: W, height: H }, clip: { frameCount: 18, fps: FPS },
      layers: [
        { id: "quiet_main", kind: "body", bodyId: "quiet_snap_blades", paletteId: "sonic_indigo", frameStart: 0, seed: 44, traits: [{ instanceId: "qs_e", traitId: "fbm_erosion", params: { bite: 0.14, scale: 0.11 } }] }
      ]
    }
  },
  {
    name: "repair_mend_b", frames: 18, cols: 6, rows: 3, tailFade: true,
    proj: {
      id: "repair_mend_b", stage: { width: W, height: H }, clip: { frameCount: 18, fps: FPS },
      layers: [
        { id: "mend_sprout", kind: "body", bodyId: "repair_sprout_lift", paletteId: "mend_sprout", frameStart: 0, seed: 55, traits: [] },
        { id: "mend_gold", kind: "body", bodyId: "repair_clamp_gold", paletteId: "timber_gold", frameStart: 0, seed: 66, traits: [{ instanceId: "rm_e", traitId: "fbm_erosion", params: { bite: 0.12, scale: 0.10 } }] }
      ]
    }
  }
];

fs.mkdirSync(outDir, { recursive: true });
const summary = {};
for (const item of PROJECTS) {
  const { name, frames, cols, rows, tailFade, proj } = item;
  const clip = renderClip(proj, registry);
  const sheetW = cols * W, sheetH = rows * H;
  const sheet = new Uint8Array(sheetW * sheetH * 4);
  const counts = [];
  for (let n = 0; n < frames; n++) {
    const { front } = clip.frames[n];
    const gx = (n % cols) * W, gy = Math.floor(n / cols) * H;
    let filled = 0;
    const fadeMul = (tailFade && n >= frames - 4) ? clamp((frames - 1 - n) / 3.0, 0, 1) : 1.0;
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        const sOff = (y * W + x) * 4;
        const dOff = ((gy + y) * sheetW + (gx + x)) * 4;
        const a = (x < 2 || x >= W - 2 || y < 2 || y >= H - 2) ? 0 : Math.round(front[sOff + 3] * fadeMul);
        if (a > 0) {
          sheet[dOff] = front[sOff];
          sheet[dOff + 1] = front[sOff + 1];
          sheet[dOff + 2] = front[sOff + 2];
          sheet[dOff + 3] = a;
          if (a > 32) filled++;
        }
      }
    }
    counts.push(filled);
  }
  fs.writeFileSync(path.join(outDir, `${name}_raw.png`), encodePngRgba(sheetW, sheetH, sheet));
  summary[name] = { canvas: [sheetW, sheetH], tile: [W, H], grid: [cols, rows], frames, fps: FPS, peakPixels: Math.max(...counts), lastPixels: counts[frames - 1] };
  console.log(`Baked ${name}: ${sheetW}x${sheetH} (${cols}x${rows}, ${frames}f) peak=${summary[name].peakPixels} last=${summary[name].lastPixels}`);
}
fs.writeFileSync(path.join(outDir, "bake_summary.json"), JSON.stringify(summary, null, 2));
