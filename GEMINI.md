# GEMINI.md — Chỉ thị cho Antigravity (`mobile-app/`)

1. **Nguồn quy chuẩn bắt buộc:** Luôn đọc kỹ và tuân thủ toàn bộ `./AGENTS.md` trước khi phân tích, thiết kế hoặc thao tác với mã nguồn.
2. **Bắt buộc dùng Planning Mode:** Luôn sử dụng chế độ lập kế hoạch (Planning Mode) để trình bày kiến trúc, danh sách file thay đổi và phương án kiểm thử trên máy ảo Pixel (Android Studio) cho người dùng duyệt trước khi viết code hay chạy lệnh cài đặt.
3. **Cô lập phạm vi tuyệt đối:** Chỉ được phép tạo, sửa hoặc xóa file bên trong thư mục `mobile-app/`; nghiêm cấm tác động tới thư mục gốc và các phân hệ khác theo đúng quy định tại `./AGENTS.md`.
4. **Bám sát hệ thống thực:** Mọi kết nối API, WebSocket và xác thực JWT phải tuân thủ đúng hợp đồng dữ liệu thực tế đã định nghĩa trong `./AGENTS.md`, không tự suy đoán endpoint hay copy giao diện web.
