# Godot 4.4 + Jolt Physics Gotchas (Danh sách Bẫy cần tránh)

> Tài liệu này ghi lại những lỗi thực tế đã gặp hoặc rất hay gặp khi làm game/phim vật lý trên Godot 4.4 + Jolt Physics. **Đọc kỹ trước khi chỉnh Joint, Wheel, Collider, Explosion hoặc Slow-Mo.**

---

## 1. Dấu Motor của `HingeJoint3D` bị ngược quy tắc bàn tay phải
- **Hiện tượng:** Đặt `_spin_sign = -1.0` làm `W` chạy lùi, `A/D` bị đảo trái/phải.
- **Nguyên nhân:** Trong Godot 4 (cả Jolt và GodotPhysics), `PARAM_MOTOR_TARGET_VELOCITY > 0` quay `node_b` quanh trục **`-Z`** của hinge. Khi xoay hinge `+90°` quanh `Y` để trục Z của hinge trùng trục `+X` của xe, vận tốc motor **DƯƠNG (`+`)** mới đẩy xe đi tiến về **`-Z`**.
- **Quy tắc chuẩn:** Luôn giữ `_spin_sign = 1.0 if axle_dot >= 0.0 else -1.0` và kiểm chứng bằng bài test `test_drive_forward_z` (bấm `W` phải giảm `global_position.z`).

## 2. `Joint.global_position` KHÔNG tự di chuyển theo `RigidBody3D`
- **Hiện tượng:** Xe chạy đi 15m rồi nổ bom, khớp trên xe không gãy vì `joint.global_position` vẫn nằm tại `(0, 1.6, 0)` lúc spawn!
- **Nguyên nhân:** `PFBreakableJoint` là node con của `_joints_container` đứng yên.
- **Quy tắc chuẩn:** **TUYỆT ĐỐI KHÔNG** dùng `joint.global_position` để đo khoảng cách nổ/vỡ trong lúc Simulate. Luôn gọi `joint.get_current_world_anchor()`.

## 3. Không bao giờ scale không đều (Non-uniform Scale) lên `CollisionShape3D`
- **Hiện tượng:** Cảnh báo trong Godot Editor và va chạm bị xuyên hoặc bật văng bất thường trên Jolt Physics.
- **Quy tắc chuẩn:** Luôn giữ `scale = Vector3.ONE` trên mọi `CollisionShape3D` và chỉnh trực tiếp `shape.size` / `shape.radius` / `shape.height`.

## 4. Hai block kề nhau bị rung / nổ vật lý khi `collider == grid_size`
- **Nguyên nhân:** Nếu `grid_size = 1.0m` và `BoxShape3D.size = 1.0m`, các mặt tiếp giáp bị chồng lấn nhẹ do sai số dấu phẩy động.
- **Quy tắc chuẩn:** Luôn đặt `collider_shrink = 0.94` (collider `0.94m`, visual `0.98m`) và bật `exclude_nodes_from_collision = true` trên mọi joint.

## 5. Tường gạch hàn bằng 6DOF Joint bị đổ nguyên mảng thay vì vỡ tung
- **Nguyên nhân:** Jolt 6DOF joint rất cứng (`velocity_steps = 12`), nên cả mảng tường nghiêng theo nhau trước khi khoảng cách sai lệch giữa 2 viên gạch vượt ngưỡng `break_distance`.
- **Quy tắc chuẩn:** Kết hợp 2 cơ chế:
  1. `PFBreakableJoint` với ngưỡng giòn (`break_distance = 0.06`, `break_impulse = 5.5`) để gạch rơi xuống đất tự tách.
  2. Theo dõi va chạm trực tiếp trên từng viên gạch (`contact_monitor = true`): khi bị vật nhanh đập trúng (`rel_speed >= shatter_impact_speed`), gọi `_shatter_around(hit_pos, radius)` phá ngay các khớp vữa xung quanh điểm va chạm.

## 6. `grace_period_sec` khi mới vào Simulate Mode
- **Nguyên nhân:** Ở 1–2 frame đầu khi unfreeze, lực rơi trọng lực nhẹ có thể tạo xung vận tốc giả làm khớp giòn bị gãy ngay lúc chưa làm gì.
- **Quy tắc chuẩn:** Mọi `PFBreakableJoint` và cảm biến va chạm của Bom/Tường đều phải có `grace_period_sec` (`0.25s – 0.5s`) sau khi bắt đầu Simulate.

## 7. `get_tree().current_scene` có thể `null` trong Headless / Test Scene
- **Quy tắc chuẩn:** Khi spawn VFX động (khói, nổ, mảnh vỡ), luôn fallback:
  ```gdscript
  var host: Node = get_tree().current_scene
  if host == null:
      host = get_tree().root
  ```

## 8. Slow-Motion (`Engine.time_scale`) & Movie Maker
- Khi giảm `Engine.time_scale` xuống `0.2`, `physics_ticks_per_second` vẫn giữ 60 nhưng mỗi frame vật lý mô phỏng ít thời gian hơn nên chuyển động siêu mượt.
- **Lưu ý:** Phải reset `Engine.time_scale = 1.0` ngay khi bấm Reset hoặc thoát scene; nếu quên sẽ làm toàn bộ menu/editor sau đó bị chậm.
- Khi dùng **Godot Movie Maker**, luôn chạy kèm `--fixed-fps 60` để vật lý xác định (deterministic) và không phụ thuộc tốc độ máy.
