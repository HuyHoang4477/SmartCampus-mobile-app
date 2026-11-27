# 📱 SmartCampus BMS — Mobile Companion App (`mobile-app/`)

Ứng dụng di động **SmartCampus BMS Companion** xây dựng bằng **Flutter 3.x / Dart 3** chuẩn Material 3, tối ưu để chạy trực tiếp trên **máy ảo Pixel của Android Studio (AVD)** cũng như thiết bị Android / iOS thật, dùng chung toàn bộ nghiệp vụ và API/WebSocket của Central Backend (`:8001`).

## ✨ Tính năng theo Phân quyền RBAC
- **Admin (`Quản trị viên`):** Giám sát phòng học thời gian thực, điều khiển 7 chế độ FSM + quạt + khóa cửa, duyệt đề xuất AI HITL (kèm kiểm tra `payload_hash` Consent Integrity) & chuyển đổi Autopilot, duyệt thẻ RFID hành lang đồng bộ OLED ESP32, quản lý ca học, hỏi đáp RAG AI Chat, gán thiết bị ESP32 vào phòng, xem sức khỏe 4 phân hệ & Audit Logs.
- **Lecturer (`Giảng viên`):** Mở/đóng phiên học (`LECTURE` / `EXAM`), đối soát điểm danh sinh viên đúng giờ (`present`) và đi muộn (`late` sau 15 phút), duyệt thẻ RFID, duyệt đề xuất AI và điều khiển phòng học.
- **Student (`Sinh viên`):** Chế độ chỉ đọc thông số môi trường, trạng thái phòng học và tra cứu Trợ lý AI SmartCampus.

## 🚀 Hướng dẫn Chạy trên Máy ảo Pixel (Android Studio)

### 1. Khởi động Backend SmartCampus trên máy tính
```powershell
cd d:\SmartCampus
docker compose up -d
```
Đảm bảo Central Backend đang lắng nghe tại `http://localhost:8001` (`curl http://localhost:8001/api/system/health`).

### 2. Bật máy ảo Pixel trong Android Studio
1. Mở **Android Studio** -> **Device Manager** -> Bấm nút **Play (▶)** bên cạnh thiết bị **Pixel** (API 33 / 34 / 35).
2. Ứng dụng đã được cấu hình sẵn:
   - Cầu nối mạng `http://10.0.2.2:8001` và `ws://10.0.2.2:8001/ws/campus` (ánh xạ từ máy ảo Pixel về cổng `8001` của máy Windows).
   - `android/app/src/debug/res/xml/network_security_config.xml` cho phép Cleartext HTTP/WS ở bản `debug`.
   - `android/gradle.properties` ghim chuẩn `JDK 21` để tương thích tuyệt đối với Gradle 8.14.

### 3. Chạy ứng dụng lên máy ảo Pixel
```powershell
cd d:\SmartCampus\mobile-app

# Tải gói phụ thuộc
flutter pub get

# Phân tích tĩnh & chạy toàn bộ Unit + Widget Tests
flutter analyze
flutter test

# Khởi chạy trực tiếp lên máy ảo Pixel (hỗ trợ Hot Reload)
flutter run -d emulator-5554

# Hoặc xuất file APK debug để kéo-thả vào màn hình Pixel
flutter build apk --debug
```

> **Lưu ý khi chạy trên điện thoại thật:** Chạm vào thanh **`Server: http://10.0.2.2:8001 · Đổi IP`** ngay trên màn hình Đăng nhập và nhập địa chỉ IPv4 LAN của máy tính (ví dụ `http://192.168.1.50:8001`).
