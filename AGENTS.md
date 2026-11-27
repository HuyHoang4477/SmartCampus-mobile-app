# AGENTS.md — SmartCampus Mobile App (`mobile-app/`)

## 1. Vai trò & Tech Stack (Chuẩn hóa cho Pixel Emulator — Android Studio)
- **Vai trò:** Ứng dụng di động **SmartCampus BMS Companion** phục vụ tác nghiệp hiện trường theo 3 vai trò RBAC:
  - `admin`: Nhận cảnh báo khẩn cấp, duyệt khuyến nghị AI (HITL) & chuyển đổi Autopilot, duyệt thẻ RFID hành lang, điều khiển phòng/thiết bị, chat AI RAG, tra cứu Audit Logs & sức khỏe hệ thống.
  - `lecturer`: Khởi tạo/đóng phiên học (`RoomSession`), theo dõi điểm danh (`present`/`late`), điều khiển quạt/cửa/chế độ FSM phòng dạy.
  - `student`: Tra cứu trạng thái phòng học, nhiệt độ/độ ẩm/CO2/số người ở chế độ chỉ đọc.
- **Tech Stack:** **Flutter 3.x / Dart 3** (tích hợp gốc với Android Studio & Pixel AVD qua `adb`), `dio` (REST client), `web_socket_channel` (realtime), `flutter_secure_storage` (Android Keystore), `flutter_riverpod` (state) và `go_router` (điều hướng).

## 2. Nhóm API cốt lõi & Cơ chế Xác thực (Central Backend `:8001`)
- **Xác thực & Phân quyền thực tế (`AI + Backend/app/api/auth.py`):**
  - Dùng **JWT HS256** (`bcrypt`, thời hạn `ACCESS_TOKEN_EXPIRE_MINUTES=480` phút), **không dùng OAuth bên thứ 3**.
  - Đăng nhập qua `POST /api/auth/login/json` (JSON `{email, password}` — trường `email` nhận cả username hoặc email) hoặc `POST /api/auth/login` (`application/x-www-form-urlencoded`), trả về `{access_token, token_type: "bearer"}`; lấy hồ sơ qua `GET /api/auth/me`.
  - Gắn header `Authorization: Bearer <token>` cho mọi REST API và truyền query `?token=<token>` khi mở WebSocket `/ws/campus` (server đóng kết nối với mã `4001` nếu token không hợp lệ).

| Nhóm nghiệp vụ | Endpoints thực tế trên Central Backend (`:8001`) | Ghi chú tích hợp Mobile |
| :--- | :--- | :--- |
| **Auth & Users** | `POST /api/auth/login/json`, `POST /api/auth/signup`, `GET /api/auth/me`, `GET /api/users` | Phân luồng giao diện và ẩn/khóa nút điều khiển theo `role` (`admin`/`lecturer`/`student`). |
| **Rooms & FSM** | `GET /api/rooms`, `GET /api/rooms/{id}`, `GET/PUT /api/rooms/{id}/state`, `POST /api/rooms/{id}/fan`, `POST /api/rooms/{id}/door` | Hỗ trợ 7 chế độ FSM (`SAVING`, `SELF_STUDY`, `LECTURE`, `EXAM`, `LOCK`, `SUSPECTED`, `EMERGENCY`). |
| **AI HITL & Alerts** | `GET /api/recommendations`, `POST /api/recommendations/{id}/execute`, `GET /api/recommendations/hitl/status`, `POST /api/recommendations/hitl/toggle` | Khi `approve`, gửi kèm `action`, `notes`, `payload_hash` và xử lý lỗi `409 APPROVAL_PAYLOAD_MISMATCH`. |
| **Corridor RFID** | `GET /api/rfid/requests`, `POST /api/rfid/requests/{id}/approve`, `POST /api/rfid/requests/{id}/reject`, `GET /api/rfid` | Duyệt/từ chối thẻ lạ quét tại hành lang, đồng bộ xuống Edge Gateway (`:8000`) & OLED ESP32. |
| **Sessions & Attendance** | `GET/POST /api/sessions`, `POST /api/sessions/{id}/close`, `GET /api/sessions/{id}/attendance` | Cửa sổ điểm danh tự động `started_at + 15 phút`; hiển thị danh sách sinh viên có mặt/đi muộn. |
| **Telemetry, Chat & Logs** | `GET /api/telemetry/history`, `GET /api/telemetry/stats/{room_id}`, `GET /api/events/recent`, `POST /api/chat`, `GET /api/audit-logs`, `GET /api/system/health` | Biểu đồ 2D gọn nhẹ, hỏi đáp RAG SOP và kiểm tra trạng thái Edge (`:8000`), AI (`:8001`), MQTT (`:1883`), DB. |
| **Realtime Tunnel** | `ws://<host>:8001/ws/campus?token=<JWT>` | Gửi `subscribe`, `ping`, `execute_recommendation`; lắng nghe `room_mode_changed`, `room_telemetry`, `ai_recommendation`, `system_alert`, `card_registration_*`, `hitl_status_changed`. |

## 3. Ràng buộc đặc thù Mobile & Máy ảo Pixel (Android Studio AVD)
- **Định tuyến mạng trên Pixel Emulator (`10.0.2.2`):** Tuyệt đối **không hardcode `localhost`** (trên Pixel AVD, `localhost` trỏ vào chính OS Android ảo). Cấu hình mặc định qua `--dart-define` cho Android Emulator là `API_BASE_URL=http://10.0.2.2:8001` và `WS_BASE_URL=ws://10.0.2.2:8001/ws/campus`, kèm mục đổi IP LAN trên màn hình Login khi chạy máy thật.
- **Cho phép Cleartext HTTP/WS (Android 9+ / API 33–35 trên Pixel):** Khai báo `android/app/src/debug/res/xml/network_security_config.xml` cho phép cleartext traffic tới `10.0.2.2` và dải mạng LAN nội bộ ở bản `debug` để tránh lỗi `CLEARTEXT communication not permitted`.
- **Lưu trữ Token an toàn:** Bắt buộc lưu JWT trong **Android Keystore / iOS Keychain** qua `flutter_secure_storage` (`EncryptedSharedPreferences`); **cấm** dùng `localStorage` hoặc `SharedPreferences` thuần cho JWT.
- **Giao diện Native & Vòng đời App:** Thiết kế UI Material 3 thuần Flutter tối ưu màn hình dọc của Pixel; **không** copy DOM/CSS/Tailwind hay nhúng WebView/Three.js 3D từ `../frontend/`. Dùng `WidgetsBindingObserver` tự động reconnect `/ws/campus` khi app từ background quay lại foreground.

## 4. Cấu trúc thư mục dự kiến (`mobile-app/`)
```text
mobile-app/
├── AGENTS.md                 # Tài liệu kiến trúc & ràng buộc cho AI Agent
├── GEMINI.md                 # Chỉ thị khởi động (bắt buộc Planning Mode)
├── pubspec.yaml              # Khai báo dependencies Flutter
├── android/                  # Dự án Android gốc chạy trên Pixel AVD (kèm debug network_security_config.xml)
└── lib/
    ├── main.dart             # Entrypoint, ProviderScope & WidgetsBindingObserver
    ├── core/                 # config/ (10.0.2.2), network/ (dio + ws), router/, storage/ (Keystore), theme/, widgets/
    └── features/             # auth/, rooms/, hitl/, rfid/, sessions/, telemetry/, chat/, system/
```

## 5. Ranh giới cứng, Quy tắc DO / DON'T & Lộ trình MVP
- **Ranh giới cô lập:** Chỉ thao tác bên trong `mobile-app/`. **TUYỆT ĐỐI CẤM** sửa/thêm/xóa bất kỳ file nào tại thư mục gốc, `../frontend/`, `../AI + Backend/`, `../edge/`, `../firmware/` hay `../desktop-app/`.
- **DO:** Kiểm tra `adb devices` nhận máy ảo Pixel (`emulator-5554`) và Backend `:8001` đang chạy trước khi debug; xử lý làm mới/đăng xuất sạch khi gặp HTTP `401` hoặc WS close `4001`.
- **DON'T:** **Không** sao chép cơ chế tự tạo admin & auto-login `ensureAdminAuth()` (`admin`/`admin123456`) từ `../frontend/src/services/api.ts`; **không** gọi trực tiếp cổng nội bộ Edge `:8000` hay MQTT `:1883` từ mobile (mọi luồng đi qua Central Backend `:8001`).

| Phase | Mục tiêu MVP trên Pixel Emulator | Hạng mục hoàn thành |
| :--- | :--- | :--- |
| **Phase 1 — Foundation & Auth** | Khởi tạo Flutter, mạng Pixel AVD & xác thực JWT. | Cấu hình `10.0.2.2:8001` + Cleartext debug, Login/Logout lưu Keystore, điều hướng theo RBAC. |
| **Phase 2 — Rooms & Realtime** | Giám sát & điều khiển phòng thời gian thực. | Danh sách phòng 2D, chi tiết cảm biến, đổi mode FSM, bật/tắt quạt & khóa cửa đồng bộ qua `/ws/campus`. |
| **Phase 3 — HITL, RFID & Sessions** | Nghiệp vụ vận hành cốt lõi cho Admin & Giảng viên. | Duyệt/từ chối đề xuất AI HITL, duyệt thẻ RFID hành lang, mở/đóng ca học & xem điểm danh sinh viên. |
| **Phase 4 — AI Chat & Hardening** | Trợ lý thông minh & hoàn thiện trải nghiệm Pixel. | Màn hình chat RAG `/api/chat`, cảnh báo khẩn cấp in-app, biểu đồ lịch sử telemetry & kiểm thử E2E trên Pixel AVD. |
