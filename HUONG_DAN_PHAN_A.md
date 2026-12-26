# ChargeFlow · Phân hệ A — TV1 Nguyễn Đức Toàn

Phần bàn giao gồm tài khoản, phương tiện, danh mục đầu nối và quan hệ tương thích. Thiết kế nằm trong [tài liệu thiết kế](taikhoan-phuongtien) và bản PDF thiết kế. Bản [sơ đồ thực thể liên kết toàn hệ thống](so_do_thuc_the_toan_he_thong.md), [hình sơ đồ](sodothucthelienket.png) và [hợp đồng tích hợp](tich_hop_phan_a.md) ghi lại những điểm cần các chủ phân hệ xác nhận.

## Tệp bàn giao

| Tệp | Mục đích |
|---|---|
| `phan_a_tao_bang.sql` | Tạo 5 bảng, khóa, chỉ mục và ràng buộc. Chạy một lần trong lược đồ trống. |
| `phan_a_du_lieu_danh_muc.sql` | Danh mục vai trò và loại đầu nối. Chạy lại được, giữ bản ghi đã có cùng mã. |
| `phan_a_du_lieu_mau.sql` | Tài khoản, xe và đầu nối mẫu. Chỉ chạy một lần trong lược đồ thử nghiệm. Tài khoản mẫu không dùng để đăng nhập. |
| `phan_a_truy_van_kiem_tra.sql` | Truy vấn chỉ đọc. Năm truy vấn đầu trả về 0 dòng nếu không có sai lệch. |
| `phan_a_kiem_thu_loi.sql` | Sáu kiểm tra lỗi có chủ đích. Chỉ chạy sau khi nạp dữ liệu mẫu trên lược đồ thử nghiệm. Cần quyền tạo thủ tục. |

## Chạy bằng MySQL

Dùng MySQL 8.4 LTS và tài khoản có quyền tạo bảng. Mở MySQL trong thư mục gốc kho mã nguồn, chọn lược đồ thử nghiệm mới, sau đó chạy lần lượt các lệnh dưới đây trong trình khách MySQL.

```sql
CREATE DATABASE chargeflow_tv1_test CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE chargeflow_tv1_test;
```

```text
source phan_a_tao_bang.sql
source phan_a_du_lieu_danh_muc.sql
source phan_a_du_lieu_mau.sql
source phan_a_truy_van_kiem_tra.sql
source phan_a_kiem_thu_loi.sql
```

Kết quả kiểm thử trường hợp lỗi phải có dòng `ĐẠT: 6 kiểm tra ràng buộc phân hệ A`. Nếu kiểm thử lỗi trước bước cuối, thủ tục `kiem_thu_rang_buoc_phan_a` có thể còn tồn tại trong lược đồ thử nghiệm. Kiểm tra nguyên nhân trước khi chạy lại. Khi kết nối ứng dụng, đặt `time_zone = '+00:00'` để các cột `DATETIME` mặc định lưu UTC.

## Kết quả kiểm tra thực tế

Ngày 18/12/2026, đã chạy lệnh tạo bảng, dữ liệu danh mục hai lần, dữ liệu mẫu, truy vấn và sáu kiểm tra lỗi trên MySQL bản cộng đồng 8.0.46 trong một máy chủ thử nghiệm riêng. Lệnh tạo bảng và dữ liệu danh mục thành công. Sáu trường hợp bị từ chối đúng dự kiến gồm email trùng, hai xe mặc định đang hoạt động, hai đầu nối chính, dung lượng âm, FK không tồn tại và xóa vai trò đang được dùng. Các truy vấn phát hiện sai lệch trả về 0 dòng trên dữ liệu mẫu.

Mục tiêu dự án là MySQL 8.4 LTS. Chưa chạy trên 8.4 trong lần kiểm tra này, nên cần chạy lại bộ lệnh trên phiên bản đó trước khi đóng băng lược đồ. Chưa chạy ghép lệnh tạo bảng của cả năm phân hệ vì các khóa liên phân hệ còn điểm lệch được liệt kê trong tài liệu tích hợp.
