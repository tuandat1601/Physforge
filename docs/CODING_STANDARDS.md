# PhysForge Coding Standards & Reusability Guide

## 1. Quy ước đặt tên (Naming Conventions)

| Loại | Quy ước | Ví dụ đúng | Ví dụ sai |
|---|---|---|---|
| **Class trong Addon** | Tiền tố `PF` + PascalCase | `PFContraptionBlock`, `PFBreakableJoint`, `PFDirectorRig` | `Block`, `MyJoint` |
| **File script trong Addon** | `snake_case.gd`, block có tiền tố `pf_block_` | `pf_block_wheel.gd`, `breakable_joint.gd` | `WheelBlock.gd` |
| **Input Action** | Tiền tố `pf_` + `snake_case` | `pf_forward`, `pf_thrust`, `pf_toggle_simulate` | `ui_up`, `move` |
| **Group** | Tiền tố `pf_` + `snake_case` số nhiều | `pf_breakable_joints`, `pf_destructible_props` | `joints` |
| **Biến public / `@export`** | Rõ nghĩa, kèm đơn vị nếu dễ nhầm | `break_angle_rad`, `grace_period_sec`, `grid_rot_euler_deg` | `angle`, `time`, `rot` |
| **Biến private nội bộ** | Tiền tố `_` | `_saved_blueprint`, `_tire_body`, `_is_broken` | `savedBp` |
| **Hằng số (Constants)** | `UPPER_SNAKE_CASE` | `NEIGHBOR_DIRS`, `BLUEPRINT_SAVE_PATH` | `neighborDirs` |
| **Signal** | Quá khứ hoặc trạng thái thay đổi | `joint_broken`, `mode_changed`, `contraption_modified` | `break_joint` |

---

## 2. Nguyên tắc viết code dễ tái sử dụng (Modular & Decoupled)

### A. Tách rạch ròi Addon (`addons/physforge/`) và Demo (`demo/`)
- Code trong `addons/physforge/` **tuyệt đối không** phụ thuộc vào HUD, Scene Demo, hay tường mẫu trong `demo/`.
- Giao tiếp giữa Addon và UI/Demo **chỉ đi qua `signal`** (Addon phát `signal`, HUD/Demo lắng nghe) hoặc **API công khai** (`place_block()`, `toggle_simulation()`).

### B. Data-Driven bằng `Resource` (`PFBlockDefinition`)
- Không hardcode khối lượng, độ bền, màu sắc, đường dẫn model bên trong từng scene.
- Mọi thông số block đi qua `PFBlockDefinition`. Khi muốn thêm block mới từ Blender `.glb`, chỉ cần đăng ký 1 `PFBlockDefinition` mới vào `PFBlockRegistry` (không phải sửa code lõi).

### C. Type Hints bắt buộc (Static Typing trong GDScript)
- Luôn khai báo kiểu rõ ràng cho biến, tham số và kiểu trả về:
  ```gdscript
  func place_block(block_id: String, cell: Vector3i, rot_euler_deg: Vector3 = Vector3.ZERO) -> PFContraptionBlock:
  ```
- Giúp Godot báo lỗi ngay khi biên dịch thay vì sập lúc đang chạy hoặc quay phim.

### D. Tách Input khỏi hành vi vật lý (Chuẩn bị cho Director Timeline & Auto-Test)
- Khi thêm block mới hoặc nâng cấp Director Mode, **ưu tiên hỗ trợ đầu vào có thể ghi đè** (ví dụ đọc từ `assembly` hoặc hàm kích hoạt công khai như `detonate()`, `set_throttle(val)` thay vì chỉ đọc cứng `Input.is_action_pressed()`).
- Lợi ích: cùng 1 block có thể được điều khiển bởi **người chơi (bàn phím)**, **Timeline làm phim (tự diễn)**, hoặc **Script kiểm chứng tự động (test)**.

### E. Dọn dẹp tài nguyên & Trạng thái khi Reset / Exit
- Mọi node phụ sinh ra trong `on_simulation_start()` (như `_tire_body`, `_hinge`, VFX, Tween) **bắt buộc** phải được giải phóng trong cả `on_simulation_stop()` lẫn `_exit_tree()`.
- Luôn kiểm tra `is_instance_valid(node)` trước khi truy cập node tham chiếu chéo (đặc biệt là `body_a_ref`, `body_b_ref`, `joint`).
- Mọi thay đổi toàn cục như `Engine.time_scale` (Slow-Motion) phải luôn được reset về `1.0` trong `_exit_tree()` và khi Reset scene.

### F. Mỗi file 1 trách nhiệm (Single Responsibility)
- Giữ mỗi script gọn dưới **~300 dòng**. Nếu 1 file làm cả Camera + Build + VFX + UI thì phải tách thành các module độc lập.
