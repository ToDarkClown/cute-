/**
 * Build script that packs tools/m45_review_ui/modules/*.js + read-only catalogs
 * (mock_special_q04_q08.json, production_roads_input.json, production_scene_clusters_input.json)
 * into tools/m45_review_ui/review.js so untouched tools/m45_review.py serves everything
 * cleanly over /review.js under strict CSP (script-src 'self').
 *
 * NOTE: Does NOT modify production_roads_input.json or production_scene_clusters_input.json.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

const ROOT = path.resolve(__dirname, '../../..');
const MOD_DIR = path.join(ROOT, 'tools/m45_review_ui/modules');
const OUT = path.join(ROOT, 'tools/m45_review_ui/review.js');
const MOCK_JSON = path.join(__dirname, 'mock_special_q04_q08.json');
const ROADS_JSON = path.join(__dirname, 'production_roads_input.json');
const CLUSTERS_JSON = path.join(__dirname, 'production_scene_clusters_input.json');

// 1. Pack dev-only mock special sets (unchanged contract)
const mockRaw = fs.readFileSync(MOCK_JSON, 'utf8').trim();
const mockModule = `/* Auto-generated from design/garden-guard/m45-gemini/mock_special_q04_q08.json */\nconst M45_MOCK_SPECIAL_SETS = ${mockRaw};\n`;
fs.writeFileSync(path.join(MOD_DIR, '02_mock_specials.js'), mockModule, 'utf8');

// 2. Pack compact read-only design catalogs (60 strict roads + 48 B2 scene clusters)
//    Used by Blind Fun/Curio Mode & 300-Level Pacing Draft Planner (strictly tagged as design library, never real frozen).
const roadsDoc = JSON.parse(fs.readFileSync(ROADS_JSON, 'utf8'));
const clustersDoc = JSON.parse(fs.readFileSync(CLUSTERS_JSON, 'utf8'));

const compactRoads = (roadsDoc.candidates || []).map(r => ({
  id: r.candidate_id,
  prototype_id: r.prototype_id,
  name: r.name,
  category: r.category,
  tier: r.tier,
  paths: r.paths,
  entrances: (r.entrances || []).map(e => ({ lane: e.lane, cell: e.cell, xy: e.xy, dir: e.direction, loc: e.location })),
  terminal: r.terminal?.cell ?? null,
  home: r.recommended_home ? { cell: r.recommended_home.cell, facing: r.recommended_home.facing, spur: Boolean(r.recommended_home.spur) } : null,
  suitable_regions: r.suitable_regions || [],
  family: r.similarity_family || r.prototype_id,
  fingerprint: r.fingerprint || '',
  repetition_weight: r.repetition_weight ?? 1,
  blind_tier: r.blind_recognition_tier || '',
  top20_rank: r.top20_rank ?? null,
  metrics: r.metrics ? {
    lanes: r.metrics.lane_count,
    lengths: r.metrics.lengths,
    road_cells: r.metrics.road_cell_count,
    turns: r.metrics.turn_count
  } : null,
  known_risks: r.known_risks || []
}));

const compactClusters = (clustersDoc.clusters || []).map(cl => ({
  id: cl.id,
  region: cl.region,
  name: cl.name,
  scale_tier: cl.scale_tier,
  main_priority: cl.main_priority,
  exclusive_group: cl.exclusive_group || null,
  total_solid_cells: cl.total_solid_cells ?? (cl.solid_cell_offsets || []).length,
  bbox_wh: cl.bounding_cells_wh || [0, 0],
  intent: cl.composition_intent || '',
  non_deformable: (cl.non_deformable_members || []).map(m => m.asset_alias),
  members: (cl.members || []).map(m => ({ alias: m.asset_alias, role: m.role }))
}));

const catalogPayload = {
  schema: 'm45-design-catalogs-readonly/1.0',
  source_files: {
    roads: 'design/garden-guard/m45-gemini/production_roads_input.json',
    clusters: 'design/garden-guard/m45-gemini/production_scene_clusters_input.json'
  },
  roads_summary: roadsDoc.summary || {},
  clusters_summary: clustersDoc.summary || {},
  roads: compactRoads,
  clusters: compactClusters
};

const catalogModule = `/* Auto-generated read-only catalog from production_roads_input.json (60 roads) & production_scene_clusters_input.json (48 clusters) */\nconst M45_DESIGN_CATALOGS = ${JSON.stringify(catalogPayload)};\n`;
fs.writeFileSync(path.join(MOD_DIR, '02c_design_catalogs.js'), catalogModule, 'utf8');

// 3. Bundle all modules cleanly in sorted filename order
const files = fs.readdirSync(MOD_DIR).filter(f => f.endsWith('.js')).sort();
const parts = [
  '/* M4/M5 Upgraded Map Review Workbench & 300-Level Pacing Planner Bundle (generated from tools/m45_review_ui/modules/*.js) */',
  "'use strict';"
];
for (const f of files) {
  let code = fs.readFileSync(path.join(MOD_DIR, f), 'utf8').replace(/^'use strict';\s*/m, '');
  parts.push(`\n/* ===== MODULE: ${f} ===== */\n` + code.trim());
}
fs.writeFileSync(OUT, parts.join('\n') + '\n', 'utf8');
console.log(`Bundled ${files.length} modules -> ${path.relative(ROOT, OUT)} (${fs.statSync(OUT).size} bytes)`);
