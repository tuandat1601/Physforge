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

---

## 7. Va chạm ma (Ghost Collision) khi `queue_free()` rồi `start_simulation()` trong cùng 1 frame
- **Hiện tượng:** Khi bấm `Rec [F6]` hoặc `Replay [F7]` lúc đang ở Simulate Mode, nếu gọi `stop_simulation_and_reset()` (gọi `queue_free()` cho block/tường cũ) rồi gọi ngay `start_simulation()` trong cùng frame, các body cũ vẫn nằm trong PhysicsServer đến hết frame và đè lên body mới → xe bị giật hoặc Replay mất tính xác định.
- **Cách xử lý chuẩn:**
  1. Trước khi `queue_free()` bất kỳ `RigidBody3D` nào trong `clear_all()` / `_clear_pieces()`, luôn set `collision_layer = 0`, `collision_mask = 0`, `freeze = true`.
  2. Trong `PFDirector._restart_simulation_cleanly()`, luôn dùng `assembly.call_deferred("start_simulation")` để Jolt chỉ bật physics sau khi node cũ đã dọn xong.

---

## 8. Đệ quy vô hạn `Stack overflow (1024)` trong Setter `@export` của Godot 4
- **Hiện tượng:** Viết `@export var active_preset_index: int = 0: set(v): active_preset_index = v; apply_preset(v)` trong khi `apply_preset()` lại gán ngược `active_preset_index = posmod(...)`. Trong Godot 4, gán trực tiếp vào chính property bên trong class **vẫn kích hoạt setter** → đệ quy vô hạn.
- **Cách xử lý chuẩn:** Luôn dùng biến lót riêng `_active_preset_index` với cặp `get`/`set`, và bên trong `apply_preset()` chỉ gán vào `_active_preset_index`.

---

## 9. Subclass `PFContraptionBlock` mất node con khi user gắn `custom_scene` (`.glb`)
- **Hiện tượng:** `PFContraptionBlock._build_geometry()` chỉ gọi `_build_procedural_visual()` khi `definition.custom_scene == null`. Nếu subclass (như `PFBlockSeat`) tạo node chức năng (`_driver_mount`) bên trong `_build_procedural_visual()`, thì khi user thay model `.glb` riêng, node chức năng sẽ bị `null`.
- **Cách xử lý chuẩn:** Mọi node chức năng bắt buộc (mount point, raycast, emitter) phải được tạo trong `_build_geometry()` sau `super._build_geometry()`, không nhét vào `_build_procedural_visual()`.

---

## 10. Lỗi `Camera3D.look_at()` khi hướng nhìn song song `Vector3.UP`
- **Hiện tượng:** Khi xe lộn nhào ở góc `MOUNTED_POV` hoặc camera nhìn thẳng đứng từ trên xuống, `camera.look_at(target, Vector3.UP)` báo lỗi runtime vì vector nhìn trùng với up-vector.
- **Cách xử lý chuẩn:** Kiểm tra `var up_vec := Vector3.FORWARD if absf(look_dir.dot(Vector3.UP)) > 0.99 else Vector3.UP` trước khi gọi `look_at()`.

---

## 11. Bàn Pinball / Đường trượt 3D scale lớn bị cảm giác "lăn chậm kiểu Mặt Trăng"
- **Hiện tượng:** Bàn Pinball 3D dài `~13.6m` (gấp ~12x bàn thật `1.1m`) dùng `gravity_scale = 1.0–1.35` ở góc `8–9°` làm bi sắt rơi và lăn cực chậm.
- **Nguyên nhân:** Khi phóng to kích thước $N$ lần mà giữ nguyên trọng lực $g = 9.8\text{ m/s}^2$, thời gian lăn chậm đi $\sqrt{N}$ lần (lại nhân thêm hệ số quán tính quay $\frac{5}{7}$ của hình cầu đặc).
- **Cách xử lý chuẩn:** Bù `gravity_scale` tương ứng với tỉ lệ cảnh (ví dụ `gravity_scale = 3.5` và góc nghiêng `12°` cho bàn 13m), đồng thời nâng `PFPlunger` (`14–38 m/s`) và `PFBumper` (`18 m/s`) theo cùng tỉ lệ.

---

## 12. `PFPlunger` (`AnimatableBody3D`) bật về quá nhanh sẽ đụng & hãm ngược bóng vừa phóng
- **Hiện tượng:** Dùng `Area3D` bắn bóng lên `23 m/s`, nhưng chỉ 1–2 frame sau vận tốc bóng tụt ngay xuống `5.9 m/s` dù làn phóng không có vật cản.
- **Nguyên nhân:** Đầu đẩy `AnimatableBody3D` bật ngược về vị trí nghỉ với `release_speed > launch_speed` đuổi kịp đít bóng rồi đột ngột dừng phắt về vận tốc 0, làm Jolt kẹp/hãm vận tốc bóng.
- **Cách xử lý chuẩn:** Tắt tạm `_head_collider.disabled = true` trong `~0.18s` ngay khoảnh khắc bắn (`_fire_bodies_in_zone`) để đầu đẩy trượt về vị trí nghỉ mà không bao giờ cản bóng.

---

## 13. Cần gạt `PFFlipper` chỉ dùng kinematic rotation đánh chưa đủ mạnh
- **Hiện tượng:** Với bi sắt nặng (`mass = 2.5`, `gravity_scale = 3.5`), va chạm thuần của `AnimatableBody3D` ở vùng gần trục xoay đánh bóng nảy yếu.
- **Cách xử lý chuẩn:** Kết hợp `AnimatableBody3D` (`sync_to_physics = true`, `swing_up_speed_deg = 1350`) + `Area3D` (`_PFStrikeZone`) dọc mặt trên cần để bơm xung lực tỉ lệ theo tay đòn `lever_ratio` (`min_strike_speed` ở gốc → `max_tip_strike_speed` ở đầu cần) trong pha vung lên, kết hợp `continuous_cd = true` trên `PFKineticBall`.

---

## 14. Node `@tool` sinh mesh/collider nội bộ (`_PF*`) bị trùng lặp khi lưu `.tscn`
- **Hiện tượng:** Khi dùng `PackedScene.pack()` hoặc lưu scene trong Editor, nếu gán `child.owner = scene_root` cho các node con tự sinh bởi `@tool`, lần mở sau `@tool` lại sinh thêm 1 bộ nữa.
- **Cách xử lý chuẩn:** Không bao giờ gán `owner` cho các node nội bộ `_PF*` được sinh tự động trong `_ready()` của `@tool` script; chỉ lưu node gốc và các `@export` property trong `.tscn`.

---

## 15. Vật thể / Player / NPC bị kẹt dính collider trong ống, khe hẹp hoặc đống mảnh vỡ
- **Hiện tượng:** Bóng dừng chết giữa ống tròn (`CLOSED_TUBE`) quá khít, NPC dưới sàn dính vào vỏ ống có `backface_collision = true`, hoặc xe/player bị kẹt gầm bởi gạch vỡ sau khi công trình sập.
- **Cách xử lý chuẩn (Kiến trúc 3 tầng toàn Addon):**
  1. Dùng chuẩn 6 layer trong `PFCollisionLayers` (tách `TRACK`, `NPC_RAGDOLL`, `DEBRIS` khỏi `WORLD`/`CONTRAPTION_PLAYER`). `PFDestructibleStructure` tự chuyển mảnh vỡ sang `DEBRIS` sau `debris_delay_sec`.
  2. Luôn giữ `inner_radius >= 1.45 * object_radius` cho ống kín và bật `PFTrackRail.flow_assist_enabled = true` để đẩy vật dọc tiếp tuyến `Curve3D`.
  3. Gắn component `PFAntiStuck` làm con của mọi `RigidBody3D`/`CharacterBody3D` quan trọng (player, NPC, xe, bóng) để tự cứu 3 nấc: Nudge → Phase-Through (`0.25s`) → Safe Relocate.
