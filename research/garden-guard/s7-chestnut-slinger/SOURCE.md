# Chestnut Slinger: art source and derivation

Two original OpenAI image-generation works commissioned for this project (2026-12-18). No third-party sprites, brush textures, GIFs, or fonts were incorporated. The base brief: a small warm-copper chipmunk in a chestnut-shell hat and an apron, clear small-size silhouette, transparent ground, hand-inked warm-gouache lines. The tea-shop edition was generated using the original atlas as its reference, preserving identity and poses while adding a celadon apron embroidered with a pale tea leaf and matching cap band.

Both master PNGs: RGBA 1448 x 1086, 4 columns x 3 rows (362 source pixels per cell). Left-facing. Reading order: idle / alert / left and right walk / collect nut / raised-nut windup / throw / follow-through / hurt / interrupt / lose balance / soft nonviolent retreat. The twelve silhouettes are separately drawn.

Runtime images: game/assets/garden_guard_s5/chestnut_slinger/, PNG RGBA atlases, 4 x 3 cells of 128 x 128. Removed near-transparent stray pixels, uniformly resampled to 0.33 source scale (no independent stretching), and registered the foot baseline to row 119. The corresponding Godot resources explicitly map atlas regions to named clips. Clip timing does not decide battle hits, damage, burning, or game rewards.

SHA-256 original base: 8fea48522111969e1fbf42313ea3516c90066d825f37f2fed0c6bc3e3da3a884
SHA-256 tea-shop edition: fb70d686c5e5370acf2a41872c2561d6c10bbda5e6fbbd57abb11fc2daa4e54a
