# PhysForge Director & Game Integration Guide

Tài liệu này hướng dẫn cách **tích hợp PhysForge vào dự án game Godot 4 khác**, cách **tự chỉnh tay Camera / Ánh sáng ngay trong Inspector**, và cách **xuất phim 16:9 & 9:16 60fps**.

---

## 1. Cách nhúng vào dự án Game Godot 4 khác (3 bước)

1. Copy nguyên thư mục `addons/physforge/` sang dự án mới → vào **Project Settings → Plugins** → bật **PhysForge**.
2. Bật **Jolt Physics** trong **Project Settings → Physics → 3D → Physics Engine = Jolt Physics** (khuyên dùng cho Godot 4.4+).
3. Trong scene game của bạn, bấm **Add Node (`Ctrl+A`)**:
   - Thêm **`PFContraptionAssembly`** (lắp ráp & chạy vật lý xe/máy móc).
   - Thêm **`PFDirector`** → kéo 3 đường dẫn vào Inspector: `Assembly Path`, `World Environment Path`, `Sun Light Path`.
   - Mọi vụ nổ, vỡ tường hoặc va chạm chỉ cần gọi 1 dòng (không cần tham chiếu trực tiếp):
     ```gdscript
     get_tree().call_group("pf_directors", "notify_impact", hit_world_pos, 0.8, true)
     ```

---

## 2. Tự chỉnh tay trong Godot Inspector (Không cần sửa code)

### A. Chỉnh thông số tổng trên node `PFDirector`
- **Director Effects:**
  - `Enable Auto Slow Mo`: Bật/tắt tự động quay chậm khi nổ hoặc vỡ tường.
  - `Enable Camera Shake`: Bật/tắt rung camera theo lực va chạm.
  - `Enable Debris VFX`: Bật/tắt bắn mảnh vỡ/bụi tại điểm khớp gãy.
  - `Impact Shake Scale`: Hệ số rung mạnh/nhẹ (`0.1` – `2.0`).
- **Custom Presets:**
  - `Custom Shots`: Bấm **Add Element → New PFCameraShot** để tự tạo góc quay riêng của bạn (nếu để trống, addon tự dùng 4 góc quay mẫu).
  - `Custom Lighting Presets`: Bấm **Add Element → New PFLightingPreset** để tự pha ánh sáng & bầu trời riêng.

### B. Định nghĩa các trường trong `PFCameraShot` (Góc quay)
| Nhóm | Thông số | Ý nghĩa khi chỉnh tay |
|---|---|---|
| **Identity** | `Shot Name` | Tên góc quay hiển thị trên HUD |
| | `Mode` | `FOLLOW_CHASE` (bám sau xe), `STATIC_TRACK` (chân máy cố định lia theo xe), `MOUNTED_POV` (gắn trên mũi xe), `ORBIT_HERO` (quay vòng cung), `FREE_ORBIT` (tự do) |
| **Lens & Framing** | `Fov` | Tiêu cự góc nhìn: `35–45` (tele điện ảnh), `60–65` (chuẩn game), `75–85` (góc rộng hành động) |
| | `Local Offset` | Độ lệch vị trí máy so với xe (`X`: trái/phải, `Y`: cao/thấp, `Z`: khoảng cách sau lưng) |
| | `Fixed World Position` | Tọa độ đặt chân máy cố định (chỉ dùng khi `Mode = STATIC_TRACK`) |
| **Motion & Feel** | `Follow Smooth` | Độ mượt bám theo (`2` = lả lướt điện ảnh, `12` = bám cứng kiểu game đua xe) |
| | `Handheld Intensity` | Độ rung tay nhẹ kiểu quay phim thật (`0.0` = chân máy tuyệt đối, `0.15` = cầm tay) |
| **Depth of Field** | `Dof Enabled`, `Dof Far Distance`, `Dof Blur Amount` | Bật/tắt xóa phông hậu cảnh (bokeh) |
| **Transition** | `Transition Mode` | `CUT` (cắt cảnh tức thì) hoặc `BLEND` (lướt máy mượt trong `Blend Duration Sec`) |

### C. Định nghĩa các trường trong `PFLightingPreset` (Ánh sáng & Màu phim)
- Có thể tạo node **`PFLightingRig`** riêng trong scene và đổi `Active Preset Index` — vì có `@tool`, **bạn thấy ánh sáng, mây trời và sương mù đổi trực tiếp trong Editor** mà không cần bấm Play!
- Các thông số chính:
  - `Sun Rotation Deg`: Xoay góc nắng (vd `X = -15°` là nắng chiều đổ bóng dài, `X = -45°` là trưa rõ nét).
  - `Sun Color` & `Sun Energy`: Màu và cường độ đèn chính.
  - `Sky Top Color` / `Sky Horizon Color`: Màu đỉnh trời và chân trời.
  - `Fog Enabled` / `Fog Color` / `Fog Density`: Sương mù khí quyển tạo chiều sâu.
  - `Glow Intensity`, `Exposure`, `Contrast`, `Saturation`: Hậu kỳ màu phim chuẩn ACES Tonemap.

---

## 3. Xuất phim 60fps bằng Godot Movie Maker (16:9 & 9:16)

`SandboxHUD` và `PFAspectOverlay` sẽ **tự động ẩn** khi chạy bằng Movie Maker để khung hình sạch hoàn toàn!

### Xuất phim ngang 16:9 (YouTube — 1920×1080 @ 60fps):
```bash
godot --path /Users/tuandat/Documents/projects/physforge \
  --resolution 1920x1080 \
  --write-movie output_youtube_16x9.avi \
  --fixed-fps 60
```

### Xuất phim dọc 9:16 (Shorts / Reels / TikTok — 1080×1920 @ 60fps):
```bash
godot --path /Users/tuandat/Documents/projects/physforge \
  --resolution 1080x1920 \
  --write-movie output_shorts_9x16.avi \
  --fixed-fps 60
```

*(Mẹo: trong lúc căn góc trước khi quay Shorts, bấm phím **`V`** để bật khung ngắm 9:16 trực tiếp trên màn hình 16:9!)*
