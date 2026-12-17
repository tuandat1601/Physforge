# PhysForge — Modular Sandbox Contraption Physics Addon for Godot 4

**PhysForge** là Godot 4.4+ addon xây dựng hệ thống lắp ráp máy móc vật lý kiểu **Besiege / Trailmakers / Scrap Mechanic**:
- **Build Mode ↔ Simulate Mode:** Lắp ghép block theo grid `1×1×1m`, chuyển sang chạy vật lý chỉ bằng 1 phím (`Space`), và tự động **Reset** về đúng blueprint ban đầu.
- **Breakable Structural Joints (`PFBreakableJoint`):** Khớp nối chịu lực tự đo độ giãn, độ xoắn và xung lực va chạm — quá tải hoặc trúng nổ sẽ **gãy rời thật** (hoạt động tốt trên cả **Jolt Physics** và **GodotPhysics3D**).
- **7 loại Block tích hợp sẵn:**
  1. `core` — Command Core (tâm cỗ máy, không thể phá)
  2. `wood_frame` — Khung gỗ nhẹ
  3. `iron_block` — Khối sắt nặng (làm đầu đục phá thành / đối trọng)
  4. `motor_wheel` — Bánh xe motor dùng `HingeJoint3D` thật (lái `WASD` kiểu tank-steer)
  5. `thruster` — Tên lửa đẩy phản lực (`Shift`)
  6. `decoupler` — Chốt tách khớp nối (`X`)
  7. `explosive` — Bom nổ theo lực va chạm hoặc kích hoạt tay (`E`), phá nát cả khớp nối cỗ máy lẫn tường thành
- **Blueprint Save / Load:** Lưu và nạp bản thiết kế máy dạng JSON (`F5` / `F9`).
- **Sẵn sàng thay model Blender (`.glb`):** Mọi block đều có collider thu gọn `0.94m` và trường `custom_scene` để gắn model 3D tự làm mà không phải sửa code vật lý.

---

## Cách chạy ngay trong Godot 4.4+

1. Mở **Godot 4.4+** → chọn **Import** → trỏ tới file `project.godot` trong thư mục `physforge/`.
2. Nhấn **F5** (Play) để mở màn `demo/sandbox_scene.tscn`.
3. Xe công thành mẫu (**Starter Siege Rover**) đã được dựng sẵn trước mặt bức tường đá phá hủy được:
   - Nhấn **`Space`** để bắt đầu **Simulate**.
   - Dùng **`W / A / S / D`** để lái, giữ **`Shift`** bật tên lửa đẩy lao thẳng vào tường, nhấn **`X`** thả bom phía trước hoặc **`E`** kích nổ!
   - Nhấn **`Space`** lần nữa để **Reset** lại cả xe và tường thành về Build Mode.

---

## Điều khiển trong Demo

| Chế độ | Phím | Chức năng |
|---|---|---|
| **Chung** | `Space` | Chuyển đổi Build Mode ↔ Simulate Mode (tự Reset) |
| **Chung** | `F5` / `F9` | Lưu / Tải Blueprint JSON (`user://physforge_blueprint.json`) |
| **Build** | `Chuột trái` | Đặt block lên mặt block đang trỏ |
| **Build** | `Q` / `Chuột giữa` | Xóa block đang trỏ (trừ Core) |
| **Build** | `R` | Xoay block sắp đặt 90° quanh trục Y |
| **Build** | `1` – `6` | Chọn loại block |
| **Build** | `Giữ Chuột phải` / `Cuộn` | Xoay camera quanh máy / Zoom |
| **Simulate** | `W / A / S / D` | Lái bánh xe motor (tiến/lùi/rẽ trái/rẽ phải) |
| **Simulate** | `Shift` | Kích hoạt Thruster (tên lửa đẩy) |
| **Simulate** | `X` | Tách chốt Decoupler |
| **Simulate** | `E` | Kích nổ Bomb |

---

## Cấu trúc thư mục

```text
physforge/
├── project.godot                        # Cấu hình Jolt Physics + Input + Plugin
├── addons/physforge/
│   ├── plugin.cfg / plugin.gd           # Godot EditorPlugin đăng ký node tùy chỉnh
│   ├── core/
│   │   ├── block_definition.gd          # PFBlockDefinition (Resource dữ liệu block)
│   │   ├── block_registry.gd            # PFBlockRegistry (danh mục block + custom block)
│   │   ├── contraption_block.gd         # PFContraptionBlock (RigidBody3D cơ sở)
│   │   ├── breakable_joint.gd           # PFBreakableJoint (Generic6DOFJoint3D tự gãy)
│   │   └── contraption_assembly.gd      # PFContraptionAssembly (Build/Simulate/JSON)
│   └── blocks/
│       ├── pf_block_core.gd
│       ├── pf_block_frame.gd
│       ├── pf_block_wheel.gd
│       ├── pf_block_thruster.gd
│       ├── pf_block_decoupler.gd
│       └── pf_block_explosive.gd
└── demo/
    ├── sandbox_scene.tscn               # Màn chơi sandbox hoàn chỉnh
    ├── sandbox_builder.gd               # Camera orbit/follow + raycast đặt/xóa block
    ├── destructible_wall.gd             # Tường đá phá hủy được dùng PFBreakableJoint
    └── sandbox_hud.gd                   # UI chọn block, thông số, Save/Load
```

---

## Cách thay Model 3D từ Blender (`.glb`)

1. Model trong Blender theo kích thước chuẩn **1×1×1 mét**, **Origin (Pivot) tại tâm `(0, 0, 0)`**, hướng mặt trước là **`-Z`**.
2. Export file `.glb` vào thư mục `assets/blocks/` trong Godot.
3. Gán `PackedScene` của model đó vào `PFBlockDefinition.custom_scene` (qua `PFBlockRegistry` hoặc tạo file `.tres` từ `PFBlockDefinition`). PhysForge sẽ tự hiển thị model của bạn bên trong `VisualRoot` mà vẫn giữ nguyên toàn bộ collider chuẩn `0.94m` và logic vật lý.
