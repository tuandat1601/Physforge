# AGENTS.md — PhysForge Project Guide for AI & Developers

> **Đọc file này đầu tiên trong mọi phiên làm việc / chat mới.**
> Tài liệu này giúp bạn nắm kiến trúc trong 30 giây, biết **nên đọc file nào** và **bỏ qua file nào** để tiết kiệm context và tránh sửa nhầm.

## 1. Dự án này là gì?
**PhysForge** là Godot 4.4+ Addon (`Jolt Physics`) xây dựng hệ thống lắp ráp máy móc vật lý, phá hủy công trình kiểu *Besiege / Trailmakers*, và mở rộng thành **Phim trường Vật lý real-time** (xuất cả phim ngắn 16:9 lẫn Shorts/Reels 9:16 qua Godot Movie Maker).

## 2. Bản đồ đọc Context (Đọc gì / Tránh gì)

### Luôn đọc trước khi thay đổi kiến trúc hoặc thêm tính năng:
1. `AGENTS.md` (file này)
2. `docs/ARCHITECTURE.md` — cấu trúc thư mục, luồng dữ liệu, ranh giới Addon vs Demo
3. `docs/CODING_STANDARDS.md` — quy ước đặt tên `PF*`, tái sử dụng, tách Input khỏi Block
4. `docs/PHYSICS_GOTCHAS.md` — các bẫy Godot 4.4 + Jolt Physics đã từng gặp (bắt buộc đọc trước khi đụng Joint/Wheel/Explosion)
5. `docs/VERIFICATION_SPEC.md` — cách kiểm chứng chuẩn, không test bừa
6. `docs/DIRECTOR_GUIDE.md` — cách tích hợp vào game khác, chỉnh tay Inspector cho Camera/Ánh sáng, và xuất phim 16:9 / 9:16
7. `docs/KINETIC_GUIDE.md` — hướng dẫn dùng bộ node Pinball / đường trượt / bumper / flipper (`addons/physforge/kinetic/`)

### Chỉ đọc khi làm đúng module liên quan:
- Làm về **lắp ráp / blueprint / khớp gãy**: `addons/physforge/core/`
- Làm về **block chức năng (xe, tên lửa, bom...)**: `addons/physforge/blocks/`
- Làm về **camera / đạo diễn / slow-mo / VFX / xuất phim**: `addons/physforge/director/`
- Làm về **pinball / đường ray / ống trượt / bumper / cần gạt / bi CCD**: `addons/physforge/kinetic/`
- Làm về **màn chơi demo / HUD / tường phá hủy**: `demo/`
- Làm về **test & kiểm chứng**: `tools/verify_project.py`, `tests/pf_verification_suite.gd`

### KHÔNG cần đọc (tránh tốn context):
- `.godot/` (cache tự sinh của Godot Editor)
- `assets/` file nhị phân (`.glb`, `.png`, `.ogg`, `.avi`)
- `README.md` (chỉ là hướng dẫn end-user, không chứa spec kỹ thuật sâu)

## 3. Nguyên tắc vàng (Non-Negotiable Rules)
1. **Addon độc lập 100% với `demo/`:** Mọi file trong `addons/physforge/` **không bao giờ** được `preload()` hay tham chiếu `res://demo/...`.
2. **Mọi thay đổi xong phải chạy kiểm chứng:**
   - Bắt buộc chạy: `python3 tools/verify_project.py` (0 errors).
   - Nếu có Godot CLI hoặc mở Godot Editor: chạy `tests/pf_verification_suite.gd` và đối chiếu bảng tiêu chí trong `docs/VERIFICATION_SPEC.md`.
3. **Không sửa cảm tính:** Khi chỉnh vật lý (lực bánh xe, ngưỡng gãy khớp, độ nổ), luôn ghi lại thông số cũ/mới và kiểm tra bằng tiêu chí định lượng (ví dụ: bấm `W` phải đi theo `-Z`, bấm `D` phải rẽ phải, tông tường phải gãy tối thiểu 30% khớp vữa).
