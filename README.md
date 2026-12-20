# Yemen Knife Hit

An original portrait arcade game project built with **Godot 4**, using a Yemeni-inspired visual direction. This project is independent of Hashwa Store.

## Implemented in the current prototype
- First real-time 3D gameplay scene (`Yemen3D.tscn`) with procedural target, knife meshes, cinematic lighting, and a Yemeni-inspired architectural backdrop.
- 3D rotating target, animated knife flight, planted-knife placement, boss ring, impact bursts, and camera feedback.
- Automated headless smoke test for scene loading, target creation, knife launch, pause, and resume.
- Portrait 720×1280 game viewport and mobile-oriented GL Compatibility renderer.
- Touch, mouse, and keyboard input.
- Rotating target, thrown knives, collision detection, and retry flow.
- Stage progression with alternating rotation direction, boss encounters, and increasing difficulty.
- Pause/resume controls (top-right touch target or Escape on keyboard).
- On-screen audio mute toggle and score-persisted progress.
- Boss stages with four-hit durability, escalating movement pulse, and an additional clear bonus.
- Four knife appearances with score-based unlock thresholds and tap-to-cycle selection.
- Boss encounters every five stages with a four-hit health objective, visual armor rings, and pulsing movement.
- Score and best-score persistence in Godot's `user://` storage.
- Procedurally drawn backdrop, ornamental border, target, and knives.

## Current visual and audio direction

The current art direction is a hybrid cinematic Yemeni identity with a stylized-high presentation:
- The active main scene is now a procedural 3D slice. It uses primitive meshes and runtime materials; it is not yet a finished high-detail art asset set.
- Warm/cool atmospheric light layers over the regional skyline.
- Impact particles, short motion trails, and controlled screen shake.
- A procedurally synthesized orchestral-inspired ambient loop generated at runtime (original synthesis; not a licensed orchestral recording).

The audio layer now includes separate runtime-synthesized cues for knife throws, successful impacts, failed collisions, stage transitions, and stage clears, alongside the ambient music bed. These are original procedural sounds, not recorded orchestral assets. Dedicated Arabic typography/RTL verification, true 3D assets, production-quality recorded audio, and Android device profiling remain planned work.

## Controls
Tap/click/Space/Enter to throw, advance after a cleared stage, or retry after game over. Avoid striking knives already attached to the target.

## Run in Godot
1. Install a stable Godot 4.x release.
2. Import this folder in the Godot Project Manager.
3. Open `project.godot` and run the main scene.

## Validation status
GitHub Actions runs a Godot 4.8 headless import/parse check and a short headless main-scene launch on each push. These checks do not replace interactive testing, Android export, physical-device performance profiling, or release certification.

## Remaining production work
- Replace procedural placeholder geometry with authored, detailed 3D Yemeni assets and polished animation.
- Correctly designed Arabic typeface, RTL layout and accessibility checks across phone aspect ratios.
- Real device testing for sustained 60 FPS, thermal load, memory, battery use, and touch latency.
- Android export presets, signing configuration, APK/AAB build and installation verification.
- Dedicated Arabic font and RTL shaping validation on Android.
- Audio, particle effects, impact feedback, polished menus, and additional environments.
- More stage patterns, boss behaviours, unlockable knife skins, and settings.
- Android export configuration, device profiling, and installable APK validation.

This repository is an evolving prototype, not a final AAA release.
