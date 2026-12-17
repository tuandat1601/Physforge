# PhysForge Verification Specification (Tiêu chuẩn Kiểm chứng — Không test bừa)

Mọi thay đổi trong PhysForge **không được đánh giá bằng cảm tính**. Phải kiểm chứng qua **3 lớp đối chiếu** theo đúng thứ tự:

---

## Lớp 1: Kiểm tra tĩnh tự động (Chạy được ngay không cần mở Godot)
Lệnh chạy:
```bash
python3 tools/verify_project.py
```
**Tiêu chuẩn PASS (0 errors):**
1. **100% đường dẫn `res://`** trong `.gd`, `.tscn`, `.godot`, `.cfg` tồn tại thật trên đĩa.
2. **Ranh giới Addon sạch:** Không có file nào trong `addons/physforge/` tham chiếu `res://demo/`.
3. **Scene integrity (`.tscn`):** `load_steps` khớp đúng tổng số `ext_resource + sub_resource + 1`; không có `CollisionShape3D` nào bị đặt `scale` không đều.
4. **Chống lặp lại lỗi cũ (Regression Lint):** Không có nơi nào gọi `.global_position` trên biến khớp `PFBreakableJoint` để đo khoảng cách nổ/vỡ (phải dùng `get_current_world_anchor()`).
5. **Quy chuẩn đặt tên:** Mọi class trong `addons/physforge/` có tiền tố `PF`.

---

## Lớp 2: Kiểm chứng Vật lý & Dữ liệu định lượng trong Godot (`tests/pf_verification_suite.gd`)
Cách chạy:
- **Nếu có Godot CLI:** `godot --headless --path . --script res://tests/pf_verification_suite.gd`
- **Nếu dùng Godot Editor:** Mở `tests/pf_verification_suite.gd` (hoặc gắn vào 1 Node3D trống rồi bấm F6) — kết quả `[PASS]` / `[FAIL]` kèm số đo thực tế sẽ in ra Output Console.

| Mã Test | Hạng mục kiểm chứng | Thông số đầu vào | Tiêu chuẩn đối chiếu (Ground Truth) |
|---|---|---|---|
| **T1** | Blueprint Round-Trip | `build_starter_car()` → `to_blueprint()` → `from_blueprint()` | Số block giữ nguyên `11`, đúng 100% `id`, `grid_pos`, `grid_rot_euler_deg` |
| **T2** | Khởi tạo Joint không trùng lặp | `start_simulation()` trên Starter Rover | `active_joints > 0`, không có 2 joint nối cùng 1 cặp block |
| **T3** | Chiều Tiến (`pf_forward`) | Giả lập giữ `W` trong `1.5s` | `core.global_position.z < initial_z - 1.0` (đi về `-Z`) |
| **T4** | Chiều Lùi (`pf_backward`) | Giả lập giữ `S` trong `1.5s` | `core.global_position.z > initial_z + 0.8` (đi về `+Z`) |
| **T5** | Rẽ Phải / Rẽ Trái (`D` / `A`) | Giả lập giữ `D` (hoặc `A`) trong `1.2s` | `D` làm góc yaw giảm (`delta_yaw < -0.15 rad`, xoay phải); `A` làm góc yaw tăng (`delta_yaw > +0.15 rad`, xoay trái) |
| **T6** | Khả năng vỡ tường khi nổ / va chạm | Kích nổ `PFBlockExplosive` cách tường `2.5m` | Ít nhất **30%** số khớp vữa bị gãy (`broken_ratio >= 0.30`) |
| **T7** | Reset sạch sẽ & Determinism | `start_simulation()` → di chuyển → `stop_simulation_and_reset()` | `active_joints == 0`, `block_count == 11`, `Engine.time_scale == 1.0`, Core trở về đúng tọa độ ban đầu (`error < 0.01m`) |

---

## Lớp 3: Ma trận Playtest Thủ công (Chỉ kiểm tra cảm giác & hình ảnh sau khi Lớp 1 & 2 PASS)

| # | Thao tác trong `sandbox_scene.tscn` | Kết quả kỳ vọng | Đạt? |
|---|---|---|---|
| 1 | Mở scene (Build Mode) | Thấy rõ đèn pha xanh + mũi tên lớn chỉ hướng tường (`-Z`), đèn hậu đỏ phía sau (`+Z`), camera nhìn từ sau xe | [ ] |
| 2 | Đặt 1 block Wood Frame, xoay `R`, xóa bằng `Q` | Ghost preview bám đúng mặt block, đặt không lệch grid, xóa không xóa được Core | [ ] |
| 3 | Bấm `Space` (Simulate), giữ `W` rồi `S` | Xe lao thẳng về tường khi bấm `W`, lùi lại khi bấm `S` | [ ] |
| 4 | Nhấn `A` rồi `D` | Xe xoay đầu sang trái khi bấm `A`, sang phải khi bấm `D` | [ ] |
| 5 | Giữ `W + Shift` lao thẳng vào tường đá | Lửa thruster cháy phía sau, tông vào tường làm **gạch vỡ tung rời từng viên** tại vùng va chạm | [ ] |
| 6 | Nhấn `X` (Decoupler) rồi `E` (Bomb) | Chốt phía trước tách ra, bom nổ tạo cầu lửa và thổi bay gạch/khối xung quanh | [ ] |
| 7 | Bấm `Space` (Reset) | Xe và tường đá hồi phục nguyên vẹn như lúc đầu, không có bánh xe hay mảnh thừa rơi lại | [ ] |
