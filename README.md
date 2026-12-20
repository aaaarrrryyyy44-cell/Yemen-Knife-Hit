# Yemen Knife Hit

An original portrait arcade game project built with **Godot 4**, using a Yemeni-inspired visual direction. This repository is independent of Hashwa Store.

## Active game slice

The active entry scene is `Yemen3D.tscn`, driven by `Yemen3D.gd`.

Implemented in the current 3D slice:
- 3D rotating wooden-and-brass target with decorative studs and an imported carved Yemeni geometric face inlay.
- Imported multi-material Yemeni knife mesh with unlockable material palettes, eased flight, depth approach, and a matched bottom impact point.
- Planted-knife placement and angular collision detection.
- Boss stages every five stages, with four-hit durability and a visible armor ring.
- Stage progression, alternating spin direction, increasing rotation speed, score, best-score persistence, and deterministic transient-state cleanup on retry/stage transition.
- Impact particles, short camera shake, and target impact pulse.
- Touch, mouse, Space/Enter, and Escape controls.
- On-screen pause affordance with a top-right touch target.
- Four knife appearance palettes (classic, turquoise, crimson, jade), unlocked by best-score milestones and saved between sessions.
- Touch/click the lower-left appearance control to cycle through unlocked knife styles.
- Runtime-synthesized placeholder feedback tones cached after first use.
- Original eight-second looping orchestral-inspired music cue synthesized at runtime from layered string-like pads, low brass tones, plucked accents and soft timpani; the existing mute control stops and resumes the music with sound effects.
- Procedural stepped Sana'a-inspired mud-brick facades with recessed windows and roof crenellations.
- Portrait 720×1280 viewport and mobile-oriented GL Compatibility renderer.
- Arabic HUD labels explicitly use right-to-left text direction, including the title, score, status prompts, and skin control.
- Cinematic lighting pass with warm directional key light and tuned shadow bias, cool ambient fill, restrained atmospheric depth fog, and filmic tonemapping.
- Material response pass with bounded metallic/roughness values, Schlick-GGX specular response, and a subtle clearcoat layer for non-metallic timber and leather surfaces.
- Lightweight procedural PBR shader (`assets/shaders/yemeni_surface.gdshader`) applied per imported material surface to the carved target inlay and regional landmarks. At startup, it generates seamless 128×128 albedo, tangent-space normal, and roughness maps for clay, wood, and brass, builds mipmaps for mobile sampling, then binds them to the shader alongside material-specific color, grain, roughness, and metallic parameters.

## Asset milestone 1 — Yemeni hero meshes

The project now includes original, editable Wavefront OBJ mesh sources under `assets/models/`:
- `yemeni_knife.obj` + `yemeni_knife.mtl`: a jambiya-inspired arcade knife with a tapered blade, separate engraved fuller, cross-guard, wrapped grip, metal collars, pommel and gem accents. The six material groups allow blade, grip and gem palette changes for unlocked skins.
- `yemeni_target_inlay.obj` + `yemeni_target.mtl`: a carved target-face inlay with layered wood, dark recesses, concentric brass rings and an eight-point geometric motif.
- Both assets are loaded by the active 3D game. The old procedural knife remains as a fallback if an asset fails to import.

These are custom-built low-poly game meshes with material regions, not finished AAA sculpted assets: they do not yet include authored UV texture sets, normal/roughness maps, LOD variants, or artist-reviewed Blender source files. This milestone is accepted only after Godot import and gameplay smoke tests pass.

## Asset milestone 2 — four Yemeni environment landmarks

Four original multi-material OBJ environment meshes now live in `assets/models/` and are instantiated by the active 3D scene:
- `sanaa_tower_house.obj`: a Sana'ani tower-house facade with stepped roofline, pale gypsum/qamariya-style arched window surrounds, lattice bars, lime courses and ochre medallions.
- `shibam_tower.obj`: a Hadrami mudbrick high-rise with floor tie bands, recessed windows, plaster details and a rooftop parapet.
- `socotra_dragon_tree.obj`: a stylized Dracaena cinnabari silhouette with trunk, branching crown, radial leaf clusters and exposed roots.
- `aden_coastal_beacon.obj`: a coastal beacon with alternating sea-blue/limestone bands, slit windows, lantern room, gallery rails and a basalt plinth.

Each mesh has its own MTL material library. The game switches the visible environment chapter every five stages: Sana'a (1–5), Shibam (6–10), Socotra (11–15), then Aden (16–20), repeating thereafter. The smoke test checks that all four assets import with multiple material surfaces, contain no zero-area triangles, have finite normalized UV coordinates, and that all four chapter switches work. The knife mesh was additionally cleaned of 80 degenerate pole triangles before acceptance. All six OBJ meshes now include normalized per-face planar-projection UV coordinates; automated checks validate UV presence, finiteness and 0–1 bounds. These are a functional UV baseline, not artist-unwrapped texture atlases: seams, texel density and distortion still need DCC review before final PBR texture production.

These are original stylized low-poly game meshes, not final photogrammetry or AAA sculpted assets. Artist-authored high-resolution baked PBR sets (including reviewed tangent-space normal maps and packed roughness/metallic/ambient-occlusion maps), optimized UV atlases, authored LODs, richer set dressing and visual review on target Android devices remain future work. The current maps are runtime-generated mobile baselines, not final scanned or hand-painted production textures.

## Art direction

The intended direction is a hybrid cinematic Yemeni identity with stylized-high presentation. References such as Ghost of Tsushima, Sekiro, Hades, and Fruit Ninja are used only for broad craft principles (composition, responsiveness, animation readability, and impact feedback); no game assets, characters, or branding are copied.

Current geometry and materials are procedural placeholders designed to keep the project self-contained. The Sana'a-inspired skyline has additional facade detail, but it is not a finished authored environment. Dedicated 3D art, regional environments for Shibam/Socotra/Aden, a bundled Arabic typeface and visual verification of glyph shaping/line breaking on target devices, recorded/live orchestral performances, polished menus, and a complete cosmetics/economy system are not yet implemented in this active 3D slice. The current soundtrack is original synthesis, not a recorded orchestra.

## Android packaging milestone

The repository includes an Android export preset for ARMv7 and ARM64 plus a GitHub Actions workflow that attempts a signed **debug APK** build using a temporary CI-only debug keystore. The resulting APK is a test build, not a Play Store release. Release signing must use a developer-owned private keystore that is never committed to the repository. A Play Store submission also requires a release AAB and device/store validation.

## Controls

- Tap/click or press Space/Enter to start, throw, advance after a cleared stage, or retry.
- Tap the top-right HUD area to pause/resume.
- Tap the top-left music icon or press M to mute/unmute sound effects; the setting is saved between sessions.
- Tap the vibration icon beside the music control or press V to enable/disable mobile haptic feedback; the setting is saved between sessions.
- Press Escape to pause/resume.

Avoid striking knives already attached to the target. Boss stages require four successful hits.

## Run in Godot

1. Install Godot 4.8 stable (or a compatible Godot 4.x release).
2. Import this folder in Godot Project Manager.
3. Open `project.godot` and run the main scene.

## Automated validation

GitHub Actions runs:
- Godot headless project import/parse.
- A short headless main-scene launch.
- A gameplay smoke test covering OBJ import/material surfaces, normalized UV coverage, non-degenerate UV triangles, finite non-zero imported normals, actual use of the authored knife and target meshes, knife trajectory start, pause/resume, impact angle, planted-knife collision, boss completion, audio mute, haptic preference, settings persistence, retry cleanup, normal stage transitions, and boss-stage initialization.

The six OBJ assets currently carry face-corner UV coordinates and pass index/range checks. These are a functional projection-based unwrap baseline, not a production-certified UV atlas: texel-density consistency, seam placement, island packing/padding, texture baking, and visual inspection with PBR maps remain open art-production tasks.

Headless tests do not prove visual quality, touch feel, sustained 60 FPS, thermal behavior, memory use, or Android compatibility on a physical device.

## Release readiness

This repository is an evolving prototype, not a final AAA release or Play Store-ready build. Remaining production work includes:
- Authored high-detail Yemeni 3D assets and complete regional environment transitions.
- Full animation polish, additional boss patterns, and gameplay balancing.
- Proper Arabic font integration, RTL shaping, and accessibility testing.
- Production sound design and licensed/original orchestral music.
- Settings, cosmetics, progression UX, and polished menu/game-over flows.
- Android export presets, signing, APK/AAB generation, installation, and physical-device profiling.
- Performance, battery, thermal, memory, and touch-latency testing on representative Android devices.
