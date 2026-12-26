# Bàn giao TV1 · Tài khoản và phương tiện

Ngày đối soát 18/12/2026. Phạm vi là kho mã nguồn `DucToan-25/Database`, dự án ChargeFlow. Tài liệu môn học về chuỗi cung ứng nông sản thuộc đề tài khác nên không dùng để thiết kế lược đồ này.

## 1. Kết quả bàn giao

- Lệnh tạo bảng cho đúng 5 bảng của phân hệ A, giữ tên và kiểu dữ liệu trong [tài liệu thiết kế](taikhoan-phuongtien).
- Dữ liệu khởi tạo danh mục vai trò và đầu nối, dữ liệu mẫu tách riêng, truy vấn đối soát và kiểm thử ràng buộc.
- [sơ đồ thực thể liên kết toàn hệ thống](so_do_thuc_the_toan_he_thong.md) tổng hợp từ thiết kế các nhánh. Các tên khóa đề xuất ở Phân hệ C cần TV3 xác nhận.
- [Hướng dẫn chạy](HUONG_DAN_PHAN_A.md) ghi thứ tự và kết quả kiểm thử thực tế.

## 2. Nguồn đã đối soát

| Nhánh | Mốc ghi nhận | Nội dung và trạng thái |
|---|---|---|
| `Main` | `c440c07` | Mốc tích hợp hiện có. Không sửa trực tiếp. |
| `Nguyễn-Đức-Toàn---TV1` | `8233878` | Từ điển và sơ đồ thực thể liên kết phân hệ A, chưa có lệnh tạo bảng tại mốc đọc. |
| `Vi-Trung-Kiên---TV2` | `0cb8076` | Thiết kế trạm, trụ, cổng, bảo trì, nhật ký và hợp đồng khóa. Cần đổi kiểu khóa đầu nối dự kiến. |
| `Đặng-Trung-Hiếu---TV3` | `0f297fc` | Có SQL và tài liệu kiểm thử, nhưng SQL dùng tên tiếng Việt và mã định danh `INT` chưa khớp các bảng đã bàn giao. |
| `Lê-Quang-Huy---TV4` | `29caf85` | Có từ điển, thiết kế và kịch bản kiểm thử dạng Markdown. Khóa loại đầu nối còn lệch kiểu. |
| `Phan-thanh-tăng--tv5` | `1501755` | Có lệnh tạo bảng, dữ liệu danh mục và truy vấn Phân hệ E. Cần đối soát múi giờ, quy tắc so sánh và ràng buộc liên bảng. |

## 3. Quy ước thiết kế

| Thành phần | Quy ước |
|---|---|
| Tên bảng và cột | `lower_snake_case`; tên bảng số nhiều, ngoại lệ bảng nối `vehicle_connector_compatibility`. |
| PK | Tên thực thể số ít + `_id`. mã định danh danh mục `INT UNSIGNED`, mã định danh giao dịch và thực thể chính `BIGINT UNSIGNED`. |
| FK | Cùng tên, kiểu và dấu với PK đích. Khi có nhiều vai trò cùng trỏ tới `users`, giữ tên vai trò như `reported_by`, `payer_user_id`. |
| Giá trị đúng hoặc sai | `TINYINT(1)` với `CHECK` giới hạn 0 hoặc 1. |
| Trạng thái | `VARCHAR` kèm `CHECK` cho tập giá trị hữu hạn. |
| Thời gian | `DATETIME`, lưu UTC. Mỗi kết nối đặt `time_zone = '+00:00'`. |
| Đơn vị | Tên cột có hậu tố `_kw`, `_kwh`, `_wh` theo đơn vị thực tế. Phân hệ A dùng `DECIMAL(6,2)` cho kW và kWh. |
| Ràng buộc | `fk_`, `uq_`, `ck_`, `idx_` theo tên bảng và ý nghĩa. |
| MySQL | 8.4 LTS, InnoDB, `utf8mb4_0900_ai_ci`. Bảng lịch sử dùng `ON DELETE RESTRICT`. |

## 4. Hợp đồng tích hợp

| FK | PK đích | Kiểu cả hai đầu | Xử lý |
|---|---|---|---|
| `charge_points.connector_type_id` | `connector_types.connector_type_id` | `INT UNSIGNED` | TV2 đổi từ `BIGINT UNSIGNED`, `RESTRICT` khi xóa. |
| `maintenance_tickets.reported_by`, `assigned_to` | `users.user_id` | `BIGINT UNSIGNED` | TV2 giữ khóa người báo và người xử lý riêng. Xác nhận `assigned_to` có thể rỗng. |
| `charge_point_status_logs.changed_by` | `users.user_id` | `BIGINT UNSIGNED` | TV2 xác nhận trường hợp hệ thống đổi trạng thái không có người dùng. |
| `reservations.user_id`, `charging_sessions.user_id` | `users.user_id` | `BIGINT UNSIGNED` | TV3 dùng `RESTRICT` để giữ lịch sử. |
| `reservations.vehicle_id`, `charging_sessions.vehicle_id` | `vehicles.vehicle_id` | `BIGINT UNSIGNED` | TV3 kiểm tra xe thuộc đúng người đặt hoặc người sạc. |
| `reservations.charge_point_id`, `charging_sessions.charge_point_id` | `charge_points.charge_point_id` | `BIGINT UNSIGNED` | TV2 cung cấp khóa, TV3 nhận. Phiên không đặt trước có `reservation_id` rỗng. |
| `invoices.user_id`, `payments.payer_user_id` | `users.user_id` | `BIGINT UNSIGNED` | TV4 giữ `RESTRICT`. Người trả tiền có thể khác chủ hóa đơn. |
| `tariffs.connector_type_id` | `connector_types.connector_type_id` | `INT UNSIGNED` | TV4 đổi từ `BIGINT UNSIGNED`; cho phép `NULL` khi áp dụng chung. |
| `tariffs.station_id` | `stations.station_id` | `BIGINT UNSIGNED` | TV4 và TV2 giữ `NULL` cho biểu giá chung. |
| `invoices.session_id` | `charging_sessions.session_id` | `BIGINT UNSIGNED` | TV3 cung cấp khóa; TV4 dùng `UNIQUE` để mỗi phiên có tối đa một hóa đơn. |
| `smart_charging_profiles.station_id` | `stations.station_id` | `BIGINT UNSIGNED` | TV5 và TV2 đã ghi trong thiết kế. |
| `power_allocations.session_id` | `charging_sessions.session_id` | `BIGINT UNSIGNED` | TV5 cần TV3 thống nhất tên `session_id`. |

Các FK tới trạm, điểm sạc, phiên, hóa đơn và giao dịch cần `RESTRICT` để bảo toàn lịch sử. Với bảng nối tương thích của TV1, xóa cứng xe được phép xóa các dòng nối bằng `CASCADE`; ứng dụng ưu tiên xóa mềm xe. Phân hệ A không thêm FK chủ trạm hoặc người tạo cấu hình khi chưa được TV2/TV5 xác nhận.

### Việc cần chốt trước khi hợp nhất

1. TV2 và TV4 đổi kiểu `connector_type_id` sang `INT UNSIGNED`. TV1 đã triển khai PK này trong lệnh tạo bảng.
2. TV3 đổi `dat_cho`, `lich_su_trang_thai_dat_cho`, `phien_sac`, `chi_so_cong_to` thành `reservations`, `reservation_status_history`, `charging_sessions`, `meter_readings`. Đổi các mã định danh sang `BIGINT UNSIGNED`, thay tham chiếu `nguoi_dung`, `phuong_tien`, `dau_sac` bằng `users`, `vehicles`, `charge_points`. Tên khóa đề xuất thể hiện trong sơ đồ thực thể liên kết.
3. TV3 giữ `charging_sessions.reservation_id` cho phép giá trị rỗng và duy nhất khi có giá trị để hỗ trợ phiên vãng lai. TV3/TV5 thống nhất nhu cầu `requested_power_kw`, `target_departure_at`, `priority_level`, `WAITING_POWER` cho mở rộng.
4. TV5 đổi kết nối sang UTC và đối soát quy tắc so sánh với chuẩn chung. Khi phân bổ, kiểm tra cấu hình và phiên thuộc cùng trạm, tổng công suất theo khoảng thời gian không vượt giới hạn trạm và cấu hình. Các truy vấn kiểm tra hiện có chưa thay thế cơ chế khóa giao dịch khi ghi.
5. TV2/TV3 thống nhất chỉ nhận đặt chỗ khi cổng `AVAILABLE` và không trùng khoảng thời gian. Kiểm tra đồng thời cần khóa cổng trong giao dịch. TV4 kiểm tra chủ hóa đơn trùng chủ phiên và khóa hóa đơn khi thu hoặc hoàn tiền.
6. TV1 và TV5 rà soát bảng tối thiểu/mở rộng bên dưới, ghi nhận quyết định của nhóm trước khi đóng băng lược đồ. Chưa có xác nhận trực tiếp của các thành viên trong lần bàn giao này.

## 5. Quy tắc Phân hệ A

- Chuẩn hóa email bằng `TRIM` và chữ thường ở ứng dụng. `UNIQUE` áp dụng cả dòng xóa mềm. Số điện thoại chuẩn hóa chuẩn số điện thoại quốc tế E.164; biển số và VIN viết hoa trước khi lưu.
- Tài khoản phải có một vai trò. Ứng dụng không cấp vai trò đã ngừng hoạt động. Khi xóa mềm, đổi trạng thái tài khoản sang `INACTIVE` và ghi `deleted_at`.
- Mỗi xe thuộc một tài khoản. Không đổi chủ của xe đã có lịch sử phiên nếu chưa thống nhất cách lưu lịch sử với TV3.
- Mỗi tài khoản có tối đa một xe mặc định đang hoạt động, chưa xóa. Cột sinh ảo `active_default_user_id` và chỉ mục duy nhất bảo đảm tính nguyên tử. Khi đổi xe mặc định, bỏ cờ xe cũ trước rồi đặt cờ xe mới trong một giao dịch.
- Mỗi cặp xe và đầu nối chỉ xuất hiện một lần. Tối đa một đầu nối chính trên mỗi xe được bảo đảm bằng cột sinh ảo `primary_vehicle_id` và chỉ mục duy nhất. Đổi đầu nối chính bằng giao dịch, bỏ cờ cũ trước.
- Ứng dụng yêu cầu ít nhất một đầu nối đang hỗ trợ khi đưa xe vào sử dụng. FK không bảo đảm điều kiện có ít nhất một dòng con hoặc trạng thái `is_active` của đầu nối. Các truy vấn trong `phan_a_truy_van_kiem_tra.sql` hỗ trợ phát hiện sai lệch.
- Công suất dự kiến là giá trị nhỏ nhất trong các giới hạn đã biết của xe, loại đầu nối và cặp tương thích. Nếu thiếu dữ liệu, hiển thị giới hạn chưa xác định thay vì suy ra công suất bằng 0.

## 6. Phân loại bản tối thiểu và bản mở rộng để TV5 rà soát

Đề xuất 16 bảng tối thiểu và 20 bảng mở rộng theo bản thiết kế TV5. lệnh tạo bảng phân hệ A giữ các cột tùy chọn trong cùng lược đồ để tránh đổi hợp đồng khi mở rộng. Việc để trống một cột trong tối thiểu không có nghĩa là bỏ ràng buộc của cột đó khi có dữ liệu.

| Phân hệ | Bản tối thiểu | Bản mở rộng |
|---|---|---|
| A | `roles`, `users`, `vehicles`, `connector_types`, `vehicle_connector_compatibility` | Giữ 5 bảng, mở rộng thông tin tùy chọn khi cần. |
| B | `stations`, `chargers`, `charge_points`, `maintenance_tickets` | Thêm `charge_point_status_logs`. |
| C | `reservations`, `charging_sessions`, `meter_readings` | Thêm `reservation_status_history`. |
| D | `tariffs`, `tariff_periods`, `invoices`, `payments` | Giữ 4 bảng, hỗ trợ đầy đủ hoàn tiền và đối soát theo thiết kế TV4. |
| E | Chưa triển khai bảng điều phối. Tối thiểu vẫn cần kiểm soát giới hạn an toàn của trạm. | Thêm `smart_charging_profiles`, `power_allocations`. |

| Cột hoặc ràng buộc của phân hệ A | Bản tối thiểu | Bản mở rộng |
|---|---|---|
| `roles` và `users` | PK/FK vai trò, mã vai trò, email duy nhất, chuỗi băm mật khẩu, tên, trạng thái, cờ hoạt động và thời gian tạo/cập nhật | Số điện thoại, ảnh đại diện, thời điểm xác thực và đăng nhập, xóa mềm khi nghiệp vụ yêu cầu. Lệnh tạo bảng hiện giữ tất cả cột. |
| `vehicles` | FK chủ xe, hãng, mẫu, cờ hoạt động/mặc định, thời gian, duy nhất xe mặc định đang hoạt động | Biển số, VIN, đời xe, dung lượng và giới hạn AC/DC là tùy chọn; kiểm tra duy nhất và giá trị hợp lệ luôn áp dụng khi có dữ liệu. |
| `connector_types` | Mã duy nhất, tên, loại dòng điện, cờ hoạt động, thời gian | Tiêu chuẩn kỹ thuật, giới hạn công suất, mô tả và biểu tượng. |
| `vehicle_connector_compatibility` | PK ghép, hai FK, cờ đầu nối chính, giới hạn một đầu nối chính, thời gian | `requires_adapter`, `max_supported_power_kw`, `notes` tùy chọn. |
| Quy tắc nghiệp vụ | Email duy nhất, FK hợp lệ, ít nhất một đầu nối hoạt động khi sử dụng xe, tối đa một xe mặc định và một đầu nối chính | Nhiều vai trò qua `user_roles`, đăng nhập qua bên thứ ba hoặc đăng nhập một lần và quy trình chuyển chủ cần thiết kế riêng khi được duyệt. |
