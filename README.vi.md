# PhysForge — Addon Vật lý Lắp ráp Sandbox & Đạo diễn Phim cho Godot 4

[English](README.md) | [Tiếng Việt](README.vi.md)

**PhysForge** là Godot 4.4+ addon (`Jolt Physics`) xây dựng hệ thống lắp ráp máy móc vật lý kiểu **Besiege / Trailmakers / Scrap Mechanic**, đồng thời tích hợp **Director Module** để quay phim & Shorts vật lý 60fps (16:9 & 9:16):
- **Build Mode ↔ Simulate Mode:** Lắp ghép block theo grid `1×1×1m`, chuyển sang chạy vật lý chỉ bằng 1 phím (`Space`), và tự động **Reset** về đúng blueprint ban đầu.
- **Breakable Structural Joints (`PFBreakableJoint`):** Khớp nối chịu lực tự đo độ giãn, độ xoắn và xung lực va chạm — quá tải hoặc trúng nổ sẽ **gãy rời thật** (hoạt động tốt trên cả **Jolt Physics** và **GodotPhysics3D**).
- **7 loại Block tích hợp sẵn:** `core`, `wood_frame`, `iron_block`, `motor_wheel`, `thruster`, `decoupler`, `explosive`.
- **Director Module (`addons/physforge/director/`):**
  - Multi-Camera Preset (`C`), Ánh sáng `@tool` xem trực tiếp trong Editor (`L`), Auto & Manual Slow-Mo (`Tab`), Pooled Debris VFX, và khung căn 16:9 / 9:16 Shorts / 2.39:1 Cinema (`V`).
- **Blueprint Save / Load:** Lưu và nạp bản thiết kế máy dạng JSON (`F5` / `F9`).
- **Sẵn sàng thay model Blender (`.glb`):** Mọi block đều có collider thu gọn `0.94m` và trường `custom_scene` để gắn model 3D tự làm mà không phải sửa code vật lý.

---

## Cách chạy ngay trong Godot 4.4+

1. Mở **Godot 4.4+** → chọn **Import** → trỏ tới file `project.godot` trong thư mục `physforge/`.
2. Nhấn **F5** (Play) để mở màn `demo/sandbox_scene.tscn`.
3. Xe công thành mẫu (**Starter Siege Rover**) đã được dựng sẵn trước mặt bức tường đá phá hủy được:
   - Nhấn **`Space`** để bắt đầu **Simulate**.
   - Dùng **`W / A / S / D`** để lái, giữ **`Shift`** bật tên lửa đẩy lao thẳng vào tường, nhấn **`X`** thả bom phía trước hoặc **`E`** kích nổ!
   - Nhấn **`C`** đổi góc máy, **`L`** đổi ánh sáng, **`V`** bật khung 9:16 Shorts, giữ **`Tab`** để quay chậm Slow-Mo.
   - Nhấn **`Space`** lần nữa để **Reset** lại cả xe và tường thành về Build Mode.

---

## Kiểm chứng tự động
- Kiểm tra tĩnh ngoài Godot: `python3 tools/verify_project.py`
- Kiểm tra vật lý định lượng trong Godot: mở `tests/verification_scene.tscn` và nhấn **F6** (`T1`–`T9`).

Xem thêm tài liệu chi tiết tại [docs/DIRECTOR_GUIDE.md](docs/DIRECTOR_GUIDE.md) và [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
