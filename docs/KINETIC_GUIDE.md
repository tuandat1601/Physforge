# PhysForge Kinetic & Pinball Guide

> Hướng dẫn sử dụng nhanh module **`addons/physforge/kinetic/`** để dựng Pinball, Marble Run, cầu trượt, đường ống uốn cong, nệm cao su đàn hồi và bẫy đánh văng vật thể trong mọi dự án Godot 4.4+ (Jolt Physics).

---

## 1. Danh sách 5 Node sẵn dùng (Kéo thả trong 3D Editor)

Tất cả 5 node đều có `@tool` để **xem trước và chỉnh trực tiếp trong tab 3D Editor** mà không cần chạy game:

| Node | Kế thừa | Công dụng chính |
|---|---|---|
| **`PFTrackRail`** | `Path3D` | Vẽ đường cong `Curve3D` trong Editor → tự sinh mesh + collider trơn ma sát thấp. Chọn 3 kiểu trên Inspector: **`WIREFORM_RAILS`** (4 thanh inox song song), **`U_CHUTE`** (máng chữ U), **`CLOSED_TUBE`** (ống tròn kín bán trong suốt). |
| **`PFBumper`** | `StaticBody3D` | Nệm cao su đàn hồi & bumper đá bóng. Chọn 3 chế độ: **`ACTIVE_POP_BUMPER`** (nấm đỏ đá văng), **`ACTIVE_SLINGSHOT`** (thanh cao su đá chủ động), **`PASSIVE_RUBBER_PAD`** (nệm cao su nảy thụ động). Phát signal `bumper_hit(body, impact_pos, kick_dir)`. |
| **`PFFlipper`** | `AnimatableBody3D` | Cần gạt đánh bóng tốc độ cao (`LEFT` / `RIGHT`). Dùng `sync_to_physics = true` + vùng cảm biến `_PFStrikeZone` cộng xung lực tỉ lệ theo điểm chạm từ gốc tới đầu cần (`min_strike_speed` → `max_tip_strike_speed`). |
| **`PFPlunger`** | `AnimatableBody3D` | Lò xo kéo nén & phóng bóng. Kết hợp vùng phóng `Area3D` (`min_launch_speed` → `max_launch_speed`) và tự ngắt collider `0.18s` lúc vừa bắn để không hãm đít bóng. |
| **`PFKineticBall`** | `RigidBody3D` | Bi/bóng tốc độ cao bật sẵn **CCD (`continuous_cd = true`)** chống xuyên thanh ray/cần gạt mỏng. Có preset `STEEL_PINBALL`, `RUBBER_BOUNCY`, `HEAVY_BOWLING`, `CUSTOM`. |

---

## 2. Quy tắc căn chỉnh vật lý cho bàn Pinball / Đường trượt

### A. Tỉ lệ kích thước bàn vs Trọng lực (`gravity_scale`)
- Bàn Pinball ngoài đời chỉ dài `~1.1m`, còn bàn 3D trong Godot thường dựng dài `10–14m` (scale ~10–12x).
- Theo vật lý, khi phóng to kích thước $N$ lần mà giữ nguyên $g = 9.8\text{ m/s}^2$, thời gian bi lăn sẽ bị chậm đi $\sqrt{N}$ lần (cảm giác lờ đờ kiểu slow-mo mặt trăng).
- **Thông số chuẩn đã kiểm chứng (cho bàn dài ~13.6m, bi `radius = 0.22m`):**
  - Độ nghiêng bàn (`PinballTable.rotation_degrees.x`): **`11° – 12.5°`**
  - Bi sắt (`STEEL_PINBALL`): `mass = 2.5`, **`gravity_scale = 3.5`**, `friction = 0.05`, `bounce = 0.36`, `linear_damp = 0.004`, `angular_damp = 0.008`
  - Mặt sàn bàn: `friction = 0.05`, `bounce = 0.05` (để bi lăn tròn thật nhưng không tưng nhảy khỏi mặt bàn)
  - Lò xo phóng (`PFPlunger`): `min_launch_speed = 14.0`, `max_launch_speed = 38.0`
  - Cần gạt (`PFFlipper`): `swing_up_speed_deg = 1350.0`, `min_strike_speed = 20.0`, `max_tip_strike_speed = 34.0`
  - Pop Bumper (`PFBumper`): `min_exit_speed = 18.0`, `kick_impulse = 18.0`

### B. Mẹo vẽ đường ray `PFTrackRail` mượt & chống kẹt (`Flow Assist` + `PFAntiStuck`)
- Đặt `inner_radius` lớn hơn bán kính bi một chút:
  - Với bi `radius = 0.22m`: `WIREFORM_RAILS` dùng `inner_radius = 0.28m`, `CLOSED_TUBE` dùng `inner_radius = 0.34m` (tốt nhất `>= 1.45x` bán kính vật).
- Giữ `track_friction` thấp (`0.01 – 0.02`) và bật **`flow_assist_enabled = true`** (mặc định đã bật): `PFTrackRail` tự sinh `_PFFlowArea` dọc theo đường cong để đẩy nhẹ bất kỳ `RigidBody3D` nào bị chậm dưới `flow_min_speed`, đảm bảo **không bao giờ kẹt giữa ống** kể cả ở đoạn nằm ngang.
- Tách `Collision Layer` theo `PFCollisionLayers`: đặt ống/ray ở Layer 5 (`TRACK`) nếu cảnh có NPC chạy dưới sàn (Layer 3 `NPC_RAGDOLL`) để NPC không vướng vỏ ống.
- Với bóng, player hoặc NPC có nguy cơ kẹt khe hẹp giữa các vật cản: gắn thêm node **`PFAntiStuck`** làm con trực tiếp của `RigidBody3D`/`CharacterBody3D` để tự kích hoạt 3 nấc thoát kẹt (Nudge → Phase-Through → Safe Relocate).
- Luôn chỉnh các điểm `Curve3D` trực tiếp trong 3D Editor — `PFTrackRail` tự lắng nghe `curve_changed` và dựng lại mesh + collider ngay lập tức.

---

## 3. Tách Input để dùng chung cho Game, AI & Director Timeline
Cả `PFFlipper` và `PFPlunger` đều hỗ trợ 3 cách điều khiển:
1. Gán `input_action` (từ `Project Settings -> Input Map`) trên Inspector.
2. Gán `fallback_keycode` (ví dụ `KEY_A`, `KEY_D`, `KEY_SPACE`) để test nhanh không cần sửa `project.godot`.
3. Gọi trực tiếp từ code / Timeline / Test: `flipper.set_pressed(true/false)` và `plunger.set_pulling(true/false)`.

---

## 4. Cảnh mẫu & Kiểm chứng tự động
- **Cảnh chơi thử & chỉnh sửa 3D:** mở [demo/pinball_demo.tscn](file:///Users/tuandat/Documents/projects/physforge/demo/pinball_demo.tscn) rồi bấm **F6 (Run Current Scene)**.
  - `Space` (giữ & thả): kéo lò xo phóng bi | `A / ←` & `D / →`: gạt cần trái/phải | `1`: thả bi vào ray inox | `2`: thả bi vào ống kính | `R`: reset | `C`: đổi camera.
- **Chạy kiểm chứng 5 kịch bản vật lý headless trên Jolt:**
  ```bash
  Godot --headless --path . --script tests/pf_kinetic_verification.gd
  ```
  (Tự đo định lượng: lực phóng bi sắt qua vòm cua, độ mượt ray inox, độ mượt ống kính, tốc độ bật Pop Bumper, và lực đánh ngược lên bàn của Flipper).
