# PhysForge Director & Game Integration Guide

Tài liệu này hướng dẫn cách **tích hợp PhysForge vào dự án game Godot 4 khác**, cách **tự chỉnh tay Camera / Ánh sáng ngay trong Inspector**, và cách **xuất phim 16:9 & 9:16 60fps**.

---

## 1. Cách nhúng vào dự án Game Godot 4 khác (Siêu nhẹ — chỉ ~288 KB, 0 file model mẫu)

### Bốc tách đúng thứ cần copy (KHÔNG copy `demo/`, `tests/`, `assets/`):
Khi cài PhysForge sang dự án game khác, bạn **CHỈ copy đúng thư mục `addons/physforge/`** (100% pure GDScript, không dính bất kỳ scene demo, texture, hay model `.glb` nào):

| Thư mục trong `addons/physforge/` | Dung lượng | Chức năng | Bắt buộc? |
|---|---|---|---|
| `core/` | ~72 KB | Lõi lắp ráp, khớp gãy `PFBreakableJoint`, `PFControlBus`, `PFExplosionUtility` | **Bắt buộc** |
| `blocks/` | ~100 KB | 11 block chức năng (Core, Frame, Wheel, Thruster, Cannon, Piston, Servo, Bomb, Decoupler, **Driver Seat Ragdoll**) | Tùy chọn *(chỉ cần nếu dùng xe/máy lắp ráp)* |
| `director/` | ~96 KB | Multi-Camera, Lighting Rig, Slow-Mo, Camera Shake, Debris VFX, **AudioRig (Slow-Mo pitch)**, **InputRecorder (Replay)**, Khung 9:16 | Tùy chọn *(có thể dùng độc lập cho mọi game 3D)* |
| `scenery/` | ~36 KB | Công trình phá hủy tái sử dụng (Tường gạch, Tháp canh, Thùng nổ dây chuyền) | Tùy chọn *(chỉ cần nếu muốn prefab phá hủy)* |
| `plugin.cfg` + `plugin.gd` | ~8 KB | Đăng ký custom node trong Godot Editor | **Bắt buộc** |

> **Tuyệt đối KHÔNG cần copy:** `demo/` (sân chơi mẫu + HUD mẫu), `tests/`, `tools/`, hay thư mục `assets/` chứa model `.glb` riêng của bạn. Game mới sẽ tự cắm model `.glb` của riêng nó qua `PFBlockDefinition.custom_scene`!

### 3 bước kích hoạt:
1. Copy thư mục `addons/physforge/` sang dự án mới → vào **Project Settings → Plugins** → bật **PhysForge**.
2. Bật **Jolt Physics** trong **Project Settings → Physics → 3D → Physics Engine = Jolt Physics** (khuyên dùng cho Godot 4.4+).
3. Trong scene game của bạn, bấm **Add Node (`Ctrl+A`)**:
   - Thêm **`PFContraptionAssembly`** (lắp ráp & chạy vật lý xe/máy móc).
   - Thêm **`PFDirector`** → kéo 3 đường dẫn vào Inspector: `Assembly Path`, `World Environment Path`, `Sun Light Path`.
   - Mọi vụ nổ, vỡ tường hoặc va chạm chỉ cần gọi 1 dòng (không cần tham chiếu trực tiếp):
     ```gdscript
     # Có Slow-Mo (nổ lớn, sập tháp, đòn kết liễu)
     get_tree().call_group("pf_directors", "notify_impact", hit_world_pos, 0.9, true)

     # Không Slow-Mo (va chạm nhẹ, chỉ rung camera + bắn mảnh vỡ)
     get_tree().call_group("pf_directors", "notify_impact", hit_world_pos, 0.4, false)
     ```

---

## 2. Tự chỉnh tay trong Godot Inspector (Không cần sửa code)

### A. Chỉnh thông số tổng trên node `PFDirector`
- **Director Effects:**
  - `Enable Auto Slow Mo`: Bật/tắt tự động quay chậm khi nổ hoặc vỡ tường (có thể bật/tắt nhanh lúc chơi hoặc giữ `Tab` quay chậm bằng tay).
  - `Auto Slow Mo Min Intensity`: Ngưỡng độ mạnh tối thiểu (`0.0` – `1.0`, mặc định `0.65`) để lọc va chạm — chỉ các cú nổ/sập mạnh mới kích hoạt Slow-Mo, va chạm nhẹ giữ nguyên tốc độ thật.
  - `Enable Camera Shake`: Bật/tắt rung camera theo lực va chạm.
  - `Enable Debris VFX`: Bật/tắt bắn mảnh vỡ/bụi tại điểm khớp gãy.
  - `Enable Cinema Audio`: Bật/tắt âm thanh va chạm/nổ tổng hợp 0 MB (tự kéo trầm pitch khi Slow-Mo; có thể gán file `.wav`/`.ogg` riêng trong `PFAudioRig`).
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

---

## 4. Quy trình Quay 1 Lần – Xuất Nhiều Góc Máy (`PFInputRecorder` + `PFAudioRig`)

1. Bấm **`F6`** (hoặc nút `● Rec [F6]` trên HUD): hệ thống tự động reset vật cản, bật Simulate và ghi lại toàn bộ thao tác lái (`WASD`, `Shift`, `F`, `G`, `J/K`, `X`, `E`) theo từng `physics_tick`.
2. Lái xe thực hiện pha hành động → bấm **`F6`** hoặc **`Space`** để dừng ghi. Bản ghi tự động lưu ra `user://physforge_replay.json` (`auto_save_replay = true`).
3. Đổi góc quay (**`C`**), đổi ánh sáng (**`L`**), đổi khung ngắm (**`V`**), rồi bấm **`F7`** (`▶ Replay [F7]`): toàn bộ tường/tháp/thùng nổ tự dựng lại và **xe tự động diễn lại y hệt pha vừa quay**!
4. **Xuất phim tự động (Movie Maker):** Khi bật `auto_replay_in_movie_maker = true` trên `PFDirector` và đã có file `user://physforge_replay.json`, bạn chỉ cần chạy lệnh `--write-movie` (16:9 hoặc 9:16) — cảnh sẽ **tự động phát lại ngay từ đầu** mà không cần bấm phím!
5. **Thư viện 5 Slot Blueprint:** Trên HUD có nút **`Slot 1` .. `Slot 5`** ngay cạnh `Save (F5)` / `Load (F9)` để lưu nhiều mẫu xe/máy khác nhau mà không ghi đè lẫn nhau.

---

## 5. Gắn nhân vật `.glb` Ragdoll thật vào `PFBlockSeat`

1. Export nhân vật có xương (Armature/Rig) từ Blender dưới dạng `.glb` và kéo vào dự án Godot.
2. Mở file `.glb` (New Inherited Scene) → chọn node **`Skeleton3D`** → trên thanh menu trên cùng bấm **`Skeleton3D` → `Create Physical Skeleton`** → Godot sẽ sinh node `PhysicalBoneSimulator3D` chứa các `PhysicalBone3D`. Lưu thành `.tscn`.
3. Gán `.tscn` đó vào thuộc tính **`Driver Scene`** của `PFBlockSeat` (hoặc tạo `PFBlockDefinition` riêng kế thừa `PFBlockSeat`).
4. Khi lái bình thường, `PFBlockSeat` tự khóa ragdoll (`physical_bones_stop_simulation()`). Khi xe tông mạnh vượt ngưỡng `eject_delta_v` (mặc định `12.5 m/s`), nhân vật tự bung khỏi ghế, kích hoạt `physical_bones_start_simulation()` và bay theo quán tính va chạm! *(Nếu không gán `driver_scene`, ghế tự dùng Crash-Test Dummy procedural 0 MB).*
