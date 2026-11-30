# THIẾT KẾ CƠ SỞ DỮ LIỆU - MODULE C: ĐẶT CHỖ VÀ PHIÊN SẠC
**Dự án:** ChargeFlow — Hệ thống quản lý trạm sạc xe điện và điều phối công suất sạc  
**Hệ quản trị CSDL:** MySQL 8.4 LTS (Storage Engine: InnoDB)  
**Người phụ trách:** Thành viên 3: Lê Quang Huy-MSV:2551060628-67CNTT1 

---

## 1. Danh sách bảng và chức năng (Đầu ra Ngày 1)

Module C gồm **4 bảng** quản lý xuyên suốt vòng đời từ lúc khách đặt lịch giữ chỗ cho đến khi xe cắm sạc thực tế và ghi nhận sản lượng điện tiêu thụ:

1. **`reservations` (Lịch đặt chỗ):** Lưu trữ thông tin đặt trước một đầu sạc (`charge_point_id`) của người dùng cho một phương tiện cụ thể trong một khung thời gian xác định (`start_at` đến `end_at`), phục vụ kiểm tra xung đột lịch và giữ tài nguyên.
2. **`reservation_status_history` (Lịch sử trạng thái đặt chỗ):** Ghi nhận toàn bộ vết thay đổi trạng thái của một lịch đặt (ví dụ: từ `PENDING` $\rightarrow$ `CONFIRMED` $\rightarrow$ `CHECKED_IN` $\rightarrow$ `COMPLETED`, hoặc chuyển sang `CANCELLED` / `NO_SHOW` / `EXPIRED`), phục vụ đối soát và kiểm toán nghiệp vụ.
3. **`charging_sessions` (Phiên sạc thực tế):** Quản lý quá trình sạc điện thực tế của xe tại đầu sạc. Phiên sạc tách biệt với lịch đặt (một lịch đặt bị hủy hoặc khách không đến `NO_SHOW` sẽ không phát sinh phiên sạc; ngược lại hệ thống hỗ trợ sạc vãng lai không cần đặt trước khi `reservation_id` mang giá trị `NULL`).
4. **`meter_readings` (Chỉ số công tơ điện):** Lưu trữ chuỗi dữ liệu đo lường điện năng tích lũy (`cumulative_kwh`) theo từng mốc thời gian trong suốt phiên sạc (từ thiết bị đo hoặc bộ mô phỏng), làm cơ sở tính tiền theo từng khung giờ biểu giá ở Module D và đối chiếu công suất ở Module E.

---

## 2. Chi tiết thuộc tính, Kiểu dữ liệu, PK/FK & Ràng buộc (Đầu ra Ngày 2)

Thiết kế tuân thủ chuẩn **MySQL 8.4 (InnoDB)**, sử dụng kiểu `DECIMAL` cho chỉ số điện năng/công suất để tránh sai số dấu phẩy động và `DATETIME` cho các mốc thời gian.

### 2.1. Bảng `reservations`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `reservation_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh duy nhất của lịch đặt chỗ. |
| `reservation_code` | `VARCHAR(30)` | `UNIQUE`, `NOT NULL` | Mã đặt chỗ hiển thị cho khách (VD: `RSV-20261201-0001`). |
| `user_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `users(user_id)` (Module A) – Người thực hiện đặt chỗ. |
| `vehicle_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `vehicles(vehicle_id)` (Module A) – Xe đăng ký sạc (dùng kiểm tra tương thích đầu nối). |
| `charge_point_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `charge_points(charge_point_id)` (Module B) – Đầu sạc được giữ chỗ. |
| `start_at` | `DATETIME` | `NOT NULL` | Thời điểm bắt đầu giữ chỗ dự kiến. |
| `end_at` | `DATETIME` | `NOT NULL`, `CHECK (end_at > start_at)` | Thời điểm kết thúc giữ chỗ dự kiến (phải lớn hơn `start_at`). |
| `status` | `ENUM('PENDING','CONFIRMED','CHECKED_IN','COMPLETED','CANCELLED','NO_SHOW','EXPIRED')` | `NOT NULL`, Default `'PENDING'` | Trạng thái hiện tại của lịch đặt chỗ (`NO_SHOW`: khách đặt nhưng quá giờ không đến nhận sạc). |
| `cancel_reason` | `VARCHAR(255)` | `NULL` | Lý do hủy lịch hoặc ghi chú không đến nhận chỗ (`CANCELLED` / `NO_SHOW`). |
| `created_at` | `DATETIME` | `NOT NULL`, Default `CURRENT_TIMESTAMP` | Thời điểm tạo yêu cầu đặt chỗ. |
| `updated_at` | `DATETIME` | `NOT NULL`, `ON UPDATE CURRENT_TIMESTAMP` | Thời điểm cập nhật trạng thái gần nhất. |

* **Chỉ mục (Index) đề xuất:**
  * `idx_res_cp_time (charge_point_id, status, start_at, end_at)`: Tối ưu truy vấn kiểm tra trùng lịch trên cùng một đầu sạc.
  * `idx_res_user_time (user_id, start_at)`: Tối ưu tra cứu lịch sử đặt chỗ của khách hàng.

### 2.2. Bảng `reservation_status_history`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `history_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh bản ghi lịch sử. |
| `reservation_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `reservations(reservation_id)` (`ON DELETE RESTRICT`). |
| `old_status` | `ENUM('PENDING','CONFIRMED','CHECKED_IN','COMPLETED','CANCELLED','NO_SHOW','EXPIRED')` | `NULL` | Trạng thái trước khi thay đổi (`NULL` nếu là bản ghi khởi tạo mới). |
| `new_status` | `ENUM('PENDING','CONFIRMED','CHECKED_IN','COMPLETED','CANCELLED','NO_SHOW','EXPIRED')` | `NOT NULL` | Trạng thái mới được cập nhật (nhất quán miền giá trị với `reservations.status`). |
| `changed_by` | `BIGINT UNSIGNED` | **FK**, `NULL` | Tham chiếu `users(user_id)` (Module A) – Người thao tác (`NULL` nếu do hệ thống tự động chuyển sang `NO_SHOW` hoặc `EXPIRED`). |
| `note` | `VARCHAR(255)` | `NULL` | Ghi chú bổ sung cho lần chuyển trạng thái. |
| `changed_at` | `DATETIME` | `NOT NULL`, Default `CURRENT_TIMESTAMP` | Thời điểm ghi nhận thay đổi trạng thái. |

* **Chỉ mục (Index) đề xuất:** `idx_hist_res_time (reservation_id, changed_at)` để truy xuất dòng thời gian biến động trạng thái của một lịch đặt.

### 2.3. Bảng `charging_sessions`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `session_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh duy nhất của phiên sạc. |
| `session_code` | `VARCHAR(30)` | `UNIQUE`, `NOT NULL` | Mã phiên sạc hiển thị trên hóa đơn/ứng dụng (VD: `SES-20261201-0001`). |
| `reservation_id` | `BIGINT UNSIGNED` | **FK**, `UNIQUE`, `NULL` | Tham chiếu `reservations(reservation_id)` (Quan hệ `1 - 0..1`). `NULL` nếu khách sạc vãng lai không đặt trước. |
| `user_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `users(user_id)` (Module A) – Khách hàng thực tế sử dụng phiên sạc. |
| `vehicle_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `vehicles(vehicle_id)` (Module A) – Phương tiện thực tế đang sạc. |
| `charge_point_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `charge_points(charge_point_id)` (Module B) – Đầu sạc cấp điện thực tế. |
| `started_at` | `DATETIME` | `NOT NULL` | Thời điểm bắt đầu cắm sạc và cấp điện. |
| `ended_at` | `DATETIME` | `NULL`, `CHECK (ended_at IS NULL OR ended_at >= started_at)` | Thời điểm kết thúc phiên sạc (`NULL` khi phiên đang diễn ra). |
| `meter_start_kwh` | `DECIMAL(10,3)` | `NOT NULL`, `CHECK (meter_start_kwh >= 0)` | Chỉ số công tơ tại thời điểm bắt đầu phiên. |
| `meter_end_kwh` | `DECIMAL(10,3)` | `NULL`, `CHECK (meter_end_kwh IS NULL OR meter_end_kwh >= meter_start_kwh)` | Chỉ số công tơ tại thời điểm kết thúc (không được nhỏ hơn chỉ số đầu). |
| `total_energy_kwh` | `DECIMAL(10,3)` | `NULL`, `CHECK (total_energy_kwh IS NULL OR total_energy_kwh >= 0)` | Tổng điện năng tiêu thụ (`meter_end_kwh - meter_start_kwh`), chốt khi kết thúc phiên. |
| `status` | `ENUM('ACTIVE','COMPLETED','INTERRUPTED','FAILED')` | `NOT NULL`, Default `'ACTIVE'` | Trạng thái phiên: `'ACTIVE'` (đang sạc), `'COMPLETED'` (hoàn tất), `'INTERRUPTED'` (gián đoạn), `'FAILED'` (lỗi khởi tạo). |
| `stop_reason` | `VARCHAR(100)` | `NULL` | Nguyên nhân kết thúc (VD: `USER_STOP`, `FULL_CHARGE`, `FAULT`, `TIMEOUT`). |

* **Chỉ mục (Index) đề xuất:**
  * `idx_sess_cp_status (charge_point_id, status)`: Kiểm tra nhanh đầu sạc có đang bận phục vụ phiên `ACTIVE` nào hay không.
  * `idx_sess_time (started_at, ended_at)`: Phục vụ báo cáo sản lượng và điều phối công suất theo khung giờ.

### 2.4. Bảng `meter_readings`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `reading_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh bản ghi đo chỉ số. |
| `session_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `charging_sessions(session_id)` (`ON DELETE RESTRICT`). |
| `measured_at` | `DATETIME` | `NOT NULL` | Mốc thời gian ghi nhận chỉ số công tơ. |
| `cumulative_kwh` | `DECIMAL(10,3)` | `NOT NULL`, `CHECK (cumulative_kwh >= 0)` | Chỉ số điện năng tích lũy tại thời điểm `measured_at`. |
| `instant_power_kw` | `DECIMAL(7,2)` | `NULL`, `CHECK (instant_power_kw IS NULL OR instant_power_kw >= 0)` | Công suất tức thời tại thời điểm đo (đối chiếu giới hạn công suất với Module E). |
| `source` | `ENUM('METER','SIMULATOR','MANUAL')` | `NOT NULL`, Default `'SIMULATOR'` | Nguồn dữ liệu: `'METER'` (công tơ trạm), `'SIMULATOR'` (dữ liệu mô phỏng), `'MANUAL'` (nhân viên nhập tay). |

* **Chỉ mục (Index) đề xuất:** `uq_meter_session_time UNIQUE (session_id, measured_at)` để ngăn ghi trùng hai chỉ số tại cùng một mốc thời gian trong một phiên sạc và tối ưu truy vấn lấy bản ghi liền trước.

---

## 3. Quy tắc nghiệp vụ & Cơ chế kiểm soát toàn vẹn dữ liệu

Trong MySQL 8.4, ràng buộc `CHECK` chỉ áp dụng nội bộ trên từng dòng đơn lẻ và không hỗ trợ truy vấn con (`SUBQUERY`) sang dòng khác hoặc bảng khác. Do đó, Module C phân tách rõ cơ chế thực thi cho từng nhóm quy tắc:

### 3.1. Điều kiện chống đặt trùng & Xử lý đồng thời (Cross-row trên `reservations`)
* **Điều kiện giao nhau thời gian (Time Overlap Check):**
  Một đầu sạc (`charge_point_id`) không được có hai lịch đặt chỗ còn hiệu lực (`status IN ('PENDING', 'CONFIRMED', 'CHECKED_IN')`) giao nhau về thời gian. Với khoảng thời gian mới cần đặt là $[T_{start}, T_{end}]$, điều kiện xung đột là:
  $$\text{existing.start\_at} < T_{end} \quad \text{AND} \quad \text{existing.end\_at} > T_{start}$$
  *(Lưu ý: Đặt nối tiếp sát giờ như `08:00–09:00` và `09:00–10:00` là hợp lệ vì không thỏa mãn dấu `<` và `>` đồng thời).*
* **Cơ chế thực thi:**
  1. **Transaction + Khóa mức dòng (`SELECT ... FOR UPDATE`):** Stored Procedure đặt chỗ mở `TRANSACTION`, khóa bản ghi đầu sạc tại bảng `charge_points` (`WHERE charge_point_id = ? FOR UPDATE`) để tuần tự hóa các yêu cầu đặt đồng thời từ nhiều kết nối.
  2. **Trigger bảo vệ tầng dữ liệu (`trg_reservations_bi_check_overlap`):** Kiểm tra lại điều kiện giao nhau thời gian trước khi `INSERT` (và khi `UPDATE` thời gian) để chặn mọi thao tác chèn trực tiếp bỏ qua Procedure.

### 3.2. Tính nhất quán giữa Phiên sạc (`charging_sessions`) và Lịch đặt (`reservations`)
* **Quy tắc đồng bộ thực thể:**
  * Nếu `charging_sessions.reservation_id IS NOT NULL`, bản ghi lịch đặt được tham chiếu phải đang ở trạng thái hợp lệ (`'CONFIRMED'` hoặc `'CHECKED_IN'`).
  * Bộ ba khóa ngoại `(user_id, vehicle_id, charge_point_id)` trong `charging_sessions` **bắt buộc phải khớp 100%** với `(user_id, vehicle_id, charge_point_id)` của bản ghi `reservations` tương ứng (ngăn trường hợp khách A đặt chỗ nhưng khách B hoặc xe khác vào chiếm phiên của mã đặt đó).
  * Thời điểm bắt đầu sạc thực tế (`started_at`) phải nằm trong khung giờ hợp lệ của lịch đặt (cho phép sai số đến sớm/trễ theo quy định vận hành).
* **Cơ chế thực thi:**
  1. **Stored Procedure khởi tạo phiên (`sp_start_charging_session`):** Tự động lấy `user_id`, `vehicle_id`, `charge_point_id` từ `reservations` sang `charging_sessions`, đồng thời cập nhật trạng thái lịch đặt sang `'CHECKED_IN'` / `'COMPLETED'` trong cùng một `TRANSACTION`.
  2. **Trigger kiểm tra toàn vẹn (`trg_sessions_bi_validate_reservation`):** Trước khi `INSERT` vào `charging_sessions`, nếu `NEW.reservation_id IS NOT NULL`, Trigger đối chiếu `NEW.user_id`, `NEW.vehicle_id`, `NEW.charge_point_id` với bảng `reservations`; nếu sai lệch hoặc trạng thái lịch đặt đã bị hủy (`CANCELLED`/`NO_SHOW`/`EXPIRED`) thì phát sinh lỗi `SIGNAL SQLSTATE '45000'`.

### 3.3. Kiểm soát chuỗi thời gian và chỉ số công tơ (`meter_readings` & `charging_sessions`)
* **Các điều kiện liên dòng (Cross-row & Cross-table):**
  1. **Ràng buộc mốc thời gian đo:** Với mỗi bản ghi mới trong `meter_readings`, `measured_at` phải thỏa mãn:
     $$\text{measured\_at} \ge \text{session.started\_at} \quad \text{AND} \quad (\text{session.ended\_at IS NULL OR measured\_at} \le \text{session.ended\_at})$$
     Đồng thời `measured_at` phải lớn hơn mốc `measured_at` lớn nhất hiện có của cùng `session_id`.
  2. **Ràng buộc đơn điệu tăng của chỉ số điện:** Giá trị `cumulative_kwh` mới phải lớn hơn hoặc bằng `session.meter_start_kwh` và lớn hơn hoặc bằng `cumulative_kwh` của bản ghi đo liền trước trong cùng phiên (`NEW.cumulative_kwh >= prev_cumulative_kwh`).
  3. **Ràng buộc chốt phiên sạc:** Khi kết thúc phiên trên `charging_sessions`, `meter_end_kwh` phải lớn hơn hoặc bằng chỉ số `MAX(cumulative_kwh)` đã ghi nhận trong `meter_readings` của phiên đó, và `total_energy_kwh` được tính chuẩn xác bằng `meter_end_kwh - meter_start_kwh`.
* **Cơ chế thực thi:**
  1. **Trigger `BEFORE INSERT` trên `meter_readings` (`trg_meter_readings_bi_validate`):** Truy vấn thông tin phiên từ `charging_sessions` (kiểm tra phiên đang ở trạng thái `'ACTIVE'`) và bản ghi đo gần nhất trong `meter_readings` để chặn mọi dữ liệu công tơ đi lùi hoặc ngoài khung giờ sạc bằng `SIGNAL SQLSTATE '45000'`.
  2. **Stored Procedure kết thúc phiên (`sp_complete_charging_session`):** Khóa phiên sạc bằng `FOR UPDATE`, đối chiếu chỉ số cuối với bảng `meter_readings`, cập nhật `ended_at`, `meter_end_kwh`, `total_energy_kwh`, chuyển trạng thái sang `'COMPLETED'` và kích hoạt tạo hóa đơn sang Module D trong cùng `TRANSACTION`.

### 3.4. Điều kiện tiên quyết liên module & Bảo toàn lịch sử
* **Liên kết Module A & B:** Trước khi tạo đặt chỗ hoặc phiên sạc vãng lai, hệ thống kiểm tra đầu sạc `charge_point_id` ở trạng thái khả dụng (`AVAILABLE` / không có phiếu bảo trì mở ở Module B) và loại đầu nối của đầu sạc tương thích với `vehicle_id` qua bảng `vehicle_connector_compatibility` (Module A).
* **Không xóa cứng (No Hard Delete):** Áp dụng `ON DELETE RESTRICT` trên tất cả các khóa ngoại nội bộ của Module C; mọi thao tác hủy đều cập nhật `status` và tự động ghi log vào `reservation_status_history` thông qua Trigger `AFTER UPDATE` trên `reservations`.

---

## 4. Liên kết liên module & Sơ đồ ERD Module C

* **Liên kết đầu vào (Module C nhận FK từ module khác):**
  * `users (1) ── (N) reservations` và `users (1) ── (N) charging_sessions` *(Module A)*
  * `vehicles (1) ── (N) reservations` và `vehicles (1) ── (N) charging_sessions` *(Module A)*
  * `charge_points (1) ── (N) reservations` và `charge_points (1) ── (N) charging_sessions` *(Module B)*
* **Liên kết nội bộ Module C:**
  * `reservations (1) ── (N) reservation_status_history`
  * `reservations (1) ── (0..1) charging_sessions`
  * `charging_sessions (1) ── (N) meter_readings`
* **Liên kết đầu ra (Module khác tham chiếu tới `session_id` của Module C):**
  * `charging_sessions (1) ── (1) invoices` *(Module D - Biểu giá và thanh toán)*
  * `charging_sessions (1) ── (N) power_allocations` *(Module E - Điều phối công suất)*

```mermaid
erDiagram
    users ||--o{ reservations : "places"
    vehicles ||--o{ reservations : "reserved_for"
    charge_points ||--o{ reservations : "hosts"

    reservations ||--o{ reservation_status_history : "logs_status"
    reservations |o--o| charging_sessions : "converts_to"

    users ||--o{ charging_sessions : "initiates"
    vehicles ||--o{ charging_sessions : "charges"
    charge_points ||--o{ charging_sessions : "supplies"

    charging_sessions ||--o{ meter_readings : "records"

    reservations {
        BIGINT reservation_id PK
        VARCHAR reservation_code UK
        BIGINT user_id FK
        BIGINT vehicle_id FK
        BIGINT charge_point_id FK
        DATETIME start_at
        DATETIME end_at
        ENUM status
        VARCHAR cancel_reason
        DATETIME created_at
        DATETIME updated_at
    }

    reservation_status_history {
        BIGINT history_id PK
        BIGINT reservation_id FK
        ENUM old_status
        ENUM new_status
        BIGINT changed_by FK
        VARCHAR note
        DATETIME changed_at
    }

    charging_sessions {
        BIGINT session_id PK
        VARCHAR session_code UK
        BIGINT reservation_id FK
        BIGINT user_id FK
        BIGINT vehicle_id FK
        BIGINT charge_point_id FK
        DATETIME started_at
        DATETIME ended_at
        DECIMAL meter_start_kwh
        DECIMAL meter_end_kwh
        DECIMAL total_energy_kwh
        ENUM status
        VARCHAR stop_reason
    }

    meter_readings {
        BIGINT reading_id PK
        BIGINT session_id FK
        DATETIME measured_at
        DECIMAL cumulative_kwh
        DECIMAL instant_power_kw
        ENUM source
    }
```
