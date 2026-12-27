# PhysForge Architecture

## 1. Tầm nhìn "1 Lõi – 2 Đầu ra"
PhysForge tách biệt rõ **Lõi Addon tái sử dụng** khỏi **Cảnh Demo / Phim trường**:
- **Game Sandbox:** Người chơi lắp máy móc, phá công trình, lưu/tải Blueprint.
- **Film / Shorts Studio:** Dùng cùng bộ máy móc & công trình phá hủy được + nhân vật `.glb` từ Blender + **Director Module** (Multi-Camera, Auto Slow-Mo, VFX, Timeline) → xuất 60fps bằng Godot Movie Maker (16:9 & 9:16).

---

## 2. Cấu trúc thư mục chuẩn

```text
physforge/
├── AGENTS.md                        # Entry point cho AI / Dev mới vào
├── project.godot                    # Jolt Physics, Input Actions, Plugin config
├── docs/                            # Tài liệu kỹ thuật (Source of Truth)
│   ├── ARCHITECTURE.md              # Kiến trúc & ranh giới module (file này)
│   ├── CODING_STANDARDS.md          # Quy chuẩn đặt tên, tái sử dụng, decoupled design
│   ├── PHYSICS_GOTCHAS.md           # Danh sách bẫy vật lý Godot 4.4 / Jolt
│   ├── VERIFICATION_SPEC.md         # Tiêu chuẩn kiểm chứng & ma trận test
│   ├── DIRECTOR_GUIDE.md            # Hướng dẫn Camera/Ánh sáng & xuất phim 16:9 / 9:16
│   └── KINETIC_GUIDE.md             # Hướng dẫn Pinball / Ray uốn cong / Bumper / Flipper
├── addons/physforge/                # === PHẦN ADDON TÁI SỬ DỤNG ĐỘC LẬP ===
│   ├── plugin.cfg / plugin.gd       # Đăng ký custom node trong Godot Editor
│   ├── core/                        # Lõi lắp ráp, khớp nối tự gãy, blueprint, input bus
│   │   ├── block_definition.gd      # PFBlockDefinition (Resource cấu hình block)
│   │   ├── block_registry.gd        # PFBlockRegistry (kho block + API đăng ký custom)
│   │   ├── control_bus.gd           # PFControlBus (tách Input khỏi Block cho Replay/AI/Test)
│   │   ├── explosion_utility.gd     # PFExplosionUtility (logic nổ + chain barrel + flash VFX dùng chung)
│   │   ├── contraption_block.gd     # PFContraptionBlock (RigidBody3D cơ sở)
│   │   ├── breakable_joint.gd       # PFBreakableJoint (Generic6DOFJoint3D tự gãy, sleep-skip)
│   │   ├── contraption_assembly.gd  # PFContraptionAssembly (Build / Simulate / JSON)
│   │   ├── pf_collision_layers.gd   # PFCollisionLayers (quy ước 6 layer chống kẹt toàn source)
│   │   └── pf_anti_stuck.gd         # PFAntiStuck (component tự cứu 3 nấc cho mọi PhysicsBody3D)
│   ├── blocks/                      # Các block chức năng kế thừa PFContraptionBlock
│   │   ├── pf_block_core.gd         # Tâm cỗ máy (đèn pha -Z, đèn hậu +Z)
│   │   ├── pf_block_frame.gd        # Khung gỗ / Khối sắt nặng
│   │   ├── pf_block_wheel.gd        # Bánh xe motor HingeJoint3D (WASD)
│   │   ├── pf_block_thruster.gd     # Tên lửa phản lực (Shift)
│   │   ├── pf_block_decoupler.gd    # Chốt tách khớp (X)
│   │   ├── pf_block_explosive.gd    # Bom nổ theo va chạm / phím E
│   │   ├── pf_block_cannon.gd       # Đại bác bắn đạn có giật lùi (F)
│   │   ├── pf_block_piston.gd       # Piston đẩy thủy lực (G)
│   │   ├── pf_block_hinge.gd        # Bản lề xoay Servo / tay đập (J/K)
│   │   └── pf_block_seat.gd         # Ghế lái + Ragdoll .glb (PhysicalBoneSimulator3D) & Dummy fallback
│   ├── director/                    # Multi-Cam, Lighting, Slow-Mo, VFX, AudioRig, InputRecorder, Aspect 9:16
│   ├── kinetic/                     # Pinball & đường trượt (@tool): PFTrackRail, PFBumper, PFFlipper, PFPlunger, PFKineticBall
│   └── scenery/                     # Prefab công trình phá hủy được (Wall, Watchtower, Barrel)
├── demo/                            # === MÀN CHƠI MẪU (KHÔNG IMPORT NGƯỢC VÀO ADDON) ===
│   ├── sandbox_scene.tscn           # Scene lắp máy & phá hủy chính
│   ├── sandbox_builder.gd           # Điều khiển đặt/xóa block & camera
│   ├── destructible_wall.gd         # Tường gạch vỡ theo xung lực va chạm
│   ├── sandbox_hud.gd               # Giao diện HUD
│   ├── pinball_demo.tscn            # Scene Pinball & đường ray/ống 3D chỉnh sửa trực tiếp trong Editor
│   └── pinball_demo.gd              # Controller HUD / camera / reset cho bàn Pinball
├── tests/                           # Bộ kiểm chứng vật lý tự động trong Godot
│   ├── pf_verification_suite.gd     # Kiểm chứng lắp máy, xe, khớp gãy, nổ
│   └── pf_kinetic_verification.gd   # Kiểm chứng 5 kịch bản Pinball / Ray / Ống / Bumper / Flipper
└── tools/                           # Công cụ kiểm tra tĩnh chạy ngoài Godot
    └── verify_project.py            # Kiểm tra res://, .tscn, gotchas tự động
```

---

## 3. Luồng dữ liệu & Vòng đời (Lifecycle)

### A. Build Mode → Simulate Mode → Reset
1. **Build Mode (`is_simulating == false`):**
   - Mọi `PFContraptionBlock` bị đóng băng (`freeze = true`, `FREEZE_MODE_STATIC`).
   - Đặt/xóa/xoay theo tọa độ lưới nguyên `Vector3i` (`grid_size = 1.0m`).
   - Không có `PFBreakableJoint` nào tồn tại.
2. **Chuyển sang Simulate (`start_simulation()`):**
   - Chụp ảnh trạng thái hiện tại vào `_saved_blueprint` (Dictionary JSON-safe).
   - Quét 6 hướng lân cận (`NEIGHBOR_DIRS`), tạo `PFBreakableJoint` giữa mọi cặp block kề nhau (mỗi cặp chỉ tạo 1 joint).
   - Mở đóng băng (`freeze = false`) và gọi `on_simulation_start()` trên từng block (ví dụ: `PFBlockWheel` sinh bánh xe `RigidBody3D` + `HingeJoint3D`).
3. **Reset về Build (`stop_simulation_and_reset()`):**
   - Hủy toàn bộ joint, gọi `on_simulation_stop()` (dọn dẹp bánh xe phụ/VFX), tái tạo lại chính xác các block từ `_saved_blueprint`.
   - Đảm bảo trả `Engine.time_scale = 1.0`.

### B. Hệ trục tọa độ chuẩn (Bắt buộc thống nhất từ Blender → Godot)
- **Đơn vị:** `1 block = 1.0 × 1.0 × 1.0 mét`.
- **Hướng tiến (FRONT):** **`-Z`** (trục tiến chuẩn của Godot 3D).
- **Hướng sau (BACK):** **`+Z`**.
- **Bên phải (RIGHT):** **`+X`** | **Bên trái (LEFT):** **`-X`**.
- **Hướng lên (UP):** **`+Y`**.
- **Pivot (Origin):** Tâm khối `(0, 0, 0)` cho block 1×1×1.
- **Collider:** Luôn thu nhỏ `0.94m` (nhỏ hơn visual `0.98m`) để block kề nhau không cạ gây nổ vật lý.

### C. Kiến trúc Chống Kẹt 3 Tầng (Toàn Source)
1. **Tầng 1 — Quy ước 6 Collision Layers (`PFCollisionLayers`):**
   - Layer 1 `WORLD` (sàn/tường tĩnh) | Layer 2 `CONTRAPTION_PLAYER` (xe/player/bóng) | Layer 3 `NPC_RAGDOLL` (NPC/chuột/ragdoll) | Layer 4 `DEBRIS` (mảnh vỡ sau khi gãy, chỉ chạm `WORLD` + `DEBRIS`) | Layer 5 `TRACK` (ống/ray trên cao) | Layer 6 `SENSORS` (`Area3D`).
2. **Tầng 2 — Chống kẹt chủ động tại vật cản:**
   - `PFTrackRail`: bật sẵn **Flow Assist** (`flow_assist_enabled = true`) đẩy nhẹ mọi `RigidBody3D` dọc theo tiếp tuyến `Curve3D` nếu bị chậm trong ống/máng.
   - `PFDestructibleStructure`: mảnh vỡ sau khi gãy tự chuyển sang `PFCollisionLayers.DEBRIS` sau `debris_delay_sec` để không kẹt gầm xe/NPC.
3. **Tầng 3 — Component Tự Cứu dùng chung (`PFAntiStuck`):**
   - Gắn làm con của bất kỳ `RigidBody3D` hay `CharacterBody3D` nào (xe, player, NPC, bóng). Tự leo thang 3 nấc: **Nudge** (hích + nhấc `+Y`) → **Phase-Through** (tạm bỏ mask vật cản động `0.25s`) → **Safe Relocate** (hồi vị về `_last_safe_transform` + phát `stuck_critical`).
