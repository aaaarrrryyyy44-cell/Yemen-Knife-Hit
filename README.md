# Yemen Knife Hit

An original portrait arcade game project built with **Godot 4**, using a Yemeni-inspired visual direction. This repository is independent of Hashwa Store.

## Active game slice

The active entry scene is `Yemen3D.tscn`, driven by `Yemen3D.gd`.

Implemented in the current 3D slice:
- Procedural 3D rotating wooden-and-brass target with decorative studs.
- Knife flight with eased motion, depth approach, and a matched bottom impact point.
- Planted-knife placement and angular collision detection.
- Boss stages every five stages, with four-hit durability and a visible armor ring.
- Stage progression, alternating spin direction, increasing rotation speed, score, best-score persistence.
- Impact particles, short camera shake, and target impact pulse.
- Touch, mouse, Space/Enter, and Escape controls.
- On-screen pause affordance with a top-right touch target.
- Four knife appearance palettes (classic, turquoise, crimson, jade), unlocked by best-score milestones and saved between sessions.
- Touch/click the lower-left appearance control to cycle through unlocked knife styles.
- Runtime-synthesized placeholder feedback tones cached after first use.
- Procedural stepped Sana'a-inspired mud-brick facades with recessed windows and roof crenellations.
- Portrait 720×1280 viewport and mobile-oriented GL Compatibility renderer.

## Art direction

The intended direction is a hybrid cinematic Yemeni identity with stylized-high presentation. References such as Ghost of Tsushima, Sekiro, Hades, and Fruit Ninja are used only for broad craft principles (composition, responsiveness, animation readability, and impact feedback); no game assets, characters, or branding are copied.

Current geometry and materials are procedural placeholders designed to keep the project self-contained. The Sana'a-inspired skyline has additional facade detail, but it is not a finished authored environment. Dedicated 3D art, regional environments for Shibam/Socotra/Aden, Arabic typeface and verified RTL shaping, recorded orchestral music, polished menus, and a complete cosmetics/economy system are not yet implemented in this active 3D slice.

## Controls

- Tap/click or press Space/Enter to start, throw, advance after a cleared stage, or retry.
- Tap the top-right HUD area to pause/resume.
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
- A gameplay smoke test covering scene setup, knife trajectory start, pause/resume, impact angle, planted-knife collision, and boss completion.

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
