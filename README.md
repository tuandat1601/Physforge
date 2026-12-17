# PhysForge — Modular Sandbox Contraption Physics & Director Addon for Godot 4

[English](README.md) | [Tiếng Việt](README.vi.md)

**PhysForge** is a reusable **Godot 4.4+ (Jolt Physics)** addon for building **Besiege / Trailmakers-style modular contraption games** AND **real-time physics film/Shorts studios** (16:9 YouTube & 9:16 Reels/TikTok via Godot Movie Maker).

---

## Key Features

### 1. Modular Contraption & Destruction Physics (`addons/physforge/core/` & `blocks/`)
- **Build Mode ↔ Simulate Mode:** Snap blocks on a `1×1×1m` grid (`Space` to toggle), auto-weld adjacent blocks with breakable joints, and **instant Reset** to the pre-simulation blueprint.
- **Breakable Structural Joints (`PFBreakableJoint`):** Monitors anchor separation, twist angle, impact impulse, and blast stress — snaps cleanly on both **Jolt Physics** and **GodotPhysics3D**.
- **7 Built-in Contraption Blocks:**
  1. `core` — Command Core (indestructible, front headlight `-Z` & rear taillight `+Z`)
  2. `wood_frame` — Lightweight structural timber frame
  3. `iron_block` — Heavy reinforced metal ballast / battering ram
  4. `motor_wheel` — Motorized `HingeJoint3D` wheel (`WASD` tank-steer)
  5. `thruster` — Directional rocket booster (`Shift`)
  6. `decoupler` — Mechanical joint release (`X`)
  7. `explosive` — Impact or manual bomb (`E`) that shatters nearby contraption & structure joints
- **JSON Blueprint Save / Load:** Save and reload contraptions (`F5` / `F9`).
- **Blender `.glb` Ready:** Every `PFBlockDefinition` supports `custom_scene` with `0.94m` shrunk colliders to prevent neighbor friction/jitter.

### 2. Inspector-Friendly Director & Cinema Module (`addons/physforge/director/`)
- **Preset-Driven Multi-Camera (`PFCameraShot` + `PFCameraRig`):** Single-camera rig supporting *Chase Action*, *Low Wall Impact*, *Rover Hood POV*, and *Hero Orbit* with `CUT`/`BLEND` transitions, handheld micro-drift, DOF bokeh, and impact camera shake (`C` to cycle).
- **Live `@tool` Lighting Presets (`PFLightingPreset` + `PFLightingRig`):** Preview and tweak *Studio Daylight*, *Golden Hour*, *Dramatic Siege*, and *Night Action* live in the Godot Editor Inspector (`L` to cycle).
- **Auto & Manual Slow-Motion (`PFTimeController`):** Automatically triggers slow-mo on explosions/shatters (or hold `Tab`) and guarantees safe `Engine.time_scale = 1.0` recovery on reset/exit.
- **Object-Pooled Debris VFX (`PFCinemaVFX`):** Pre-allocated `GPUParticles3D` pool for smooth 60fps brick/wood shattering.
- **Aspect Ratio Framing Overlay (`PFAspectOverlay`):** Toggle `16:9 Full`, `9:16 Shorts`, and `2.39:1 Cinema` framing guides (`V`), automatically hidden during Godot Movie Maker recording.

---

## Quick Start (Godot 4.4+)

1. Clone this repository and import `project.godot` in **Godot 4.4+**.
2. Press **F5** to launch `demo/sandbox_scene.tscn`.
3. A **Starter Siege Rover** is pre-built facing a destructible stone wall:
   - Press **`Space`** to enter **Simulate Mode**.
   - Drive with **`W / A / S / D`**, hold **`Shift`** for rocket boost, press **`X`** to detach the front bomb, or **`E`** to detonate!
   - Press **`C`** (Camera Shot), **`L`** (Lighting Mood), **`V`** (9:16 Shorts Frame), or hold **`Tab`** (Slow-Mo).
   - Press **`Space`** again to **Reset** both the rover and the wall.

---

## Controls

| Mode | Input | Action |
|---|---|---|
| **Global** | `Space` | Toggle Build Mode ↔ Simulate Mode (auto-resets) |
| **Global** | `F5` / `F9` | Save / Load Blueprint JSON |
| **Build** | `Left Click` | Place selected block on hovered face |
| **Build** | `Q` / `Middle Click` | Delete hovered block (except Core) |
| **Build** | `R` | Rotate placement 90° around Y |
| **Build** | `1` – `6` | Select block type |
| **Build** | `Right Drag` / `Scroll` | Orbit camera / Zoom |
| **Simulate** | `W / A / S / D` | Drive & tank-steer motorized wheels |
| **Simulate** | `Shift` | Fire rocket thrusters |
| **Simulate** | `X` | Trigger decouplers |
| **Simulate** | `E` | Detonate explosives |
| **Director** | `C` / `L` / `V` / `Tab` | Cycle Camera Shot / Lighting / Aspect Guide / Hold Slow-Mo |

---

## Exporting 60fps Video (Godot Movie Maker)

HUD and framing overlays hide automatically when running in Movie Maker mode:

```bash
# 16:9 YouTube (1920x1080 @ 60fps)
godot --path . --resolution 1920x1080 --write-movie output_16x9.avi --fixed-fps 60

# 9:16 Shorts / Reels / TikTok (1080x1920 @ 60fps)
godot --path . --resolution 1080x1920 --write-movie output_9x16.avi --fixed-fps 60
```

---

## Verification & Quality Gates

- **Layer 1 (Static checks — no Godot required):**
  ```bash
  python3 tools/verify_project.py
  ```
- **Layer 2 (Quantitative Physics Suite in Godot):** Open `tests/verification_scene.tscn` and press **F6** to run automated assertions (`T1`–`T9`: blueprint round-trip, joint creation, forward/reverse/steering vectors, explosion wall shattering, reset determinism, Director shots/lighting, and slow-mo safety).

---

## Documentation
- [AGENTS.md](AGENTS.md) — AI / Developer context map
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — Module boundaries & coordinate conventions
- [docs/CODING_STANDARDS.md](docs/CODING_STANDARDS.md) — Naming & reusability rules
- [docs/PHYSICS_GOTCHAS.md](docs/PHYSICS_GOTCHAS.md) — Godot 4.4 + Jolt Physics pitfalls
- [docs/DIRECTOR_GUIDE.md](docs/DIRECTOR_GUIDE.md) — Game integration & Inspector editing guide
- [docs/VERIFICATION_SPEC.md](docs/VERIFICATION_SPEC.md) — 3-layer verification spec
