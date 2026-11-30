# CHARGEFLOW - THIẾT KẾ CƠ SỞ DỮ LIỆU MODULE C: ĐẶT CHỖ VÀ PHIÊN SẠC

* **Phụ trách:** Thành viên 3
* **Hệ quản trị CSDL:** MySQL 8.4 LTS (Storage Engine: InnoDB, Charset: `utf8mb4`, Collation: `utf8mb4_unicode_ci`)
* **Phạm vi bàn giao:** Thiết kế chi tiết 4 bảng (`reservations`, `reservation_status_history`, `charging_sessions`, `meter_readings`), khóa chính/khóa ngoại, ràng buộc toàn vẹn, quy tắc chống đặt trùng và sơ đồ ERD liên kết module.

---

## 1. Danh sách bảng & Chức năng nghiệp vụ

Module C quản lý toàn bộ vòng đời tương tác của xe điện tại trạm sạc: từ khâu giữ chỗ theo khung giờ cho đến khi cắm sạc thực tế và ghi nhận sản lượng điện tiêu thụ từng mốc thời gian.

| STT | Tên bảng | Mô tả chức năng chính |
| :---: | :--- | :--- |
| 1 | `reservations` | Lưu trữ yêu cầu đặt trước một đầu sạc (`charge_point_id`) của khách hàng cho phương tiện cụ thể trong khung giờ dự kiến (`start_at` – `end_at`). Là bảng trung tâm để kiểm tra xung đột lịch đặt. |
| 2 | `reservation_status_history` | Ghi nhận toàn bộ lịch sử chuyển đổi trạng thái của mỗi lịch đặt chỗ (VD: `PENDING` $\rightarrow$ `CONFIRMED` $\rightarrow$ `COMPLETED` hoặc `CANCELLED` / `EXPIRED`), phục vụ truy vết và đối soát. |
| 3 | `charging_sessions` | Quản lý phiên sạc điện thực tế tại đầu sạc. Tách biệt hoàn toàn với lịch đặt: một lịch đặt có thể bị hủy hoặc khách không đến (`NO_SHOW`) nên không tạo phiên sạc; hệ thống cũng hỗ trợ khách sạc vãng lai không cần đặt trước (`reservation_id` cho phép `NULL`). |
| 4 | `meter_readings` | Lưu chuỗi chỉ số công tơ điện tích lũy (`cumulative_kwh`) và công suất tức thời theo từng mốc thời gian trong suốt phiên sạc, làm dữ liệu đầu vào để Module D tính tiền theo khung giờ biểu giá và Module E giám sát điều phối công suất. |

---

## 2. Chi tiết thuộc tính, Kiểu dữ liệu, PK/FK & Ràng buộc

### 2.1. Bảng `reservations` (Lịch đặt chỗ)
* **Mục đích:** Quản lý thông tin đặt trước đầu sạc và làm cơ sở ngăn chặn đặt trùng thời gian.
* **Khóa chính (PK):** `reservation_id`

| Tên cột | Kiểu dữ liệu (MySQL 8.4) | Null | Mặc định | Ràng buộc / Khóa | Mô tả chi tiết & Quy tắc nghiệp vụ |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `reservation_id` | `BIGINT UNSIGNED` | NO | `AUTO_INCREMENT` | **PK** | Mã định danh duy nhất của lịch đặt chỗ. |
| `reservation_code` | `VARCHAR(30)` | NO | - | `UNIQUE` | Mã đặt chỗ hiển thị cho người dùng/nhân viên (VD: `RSV-20261201-0001`). |
| `user_id` | `BIGINT UNSIGNED` | NO | - | **FK** $\rightarrow$ `users(user_id)` | Khách hàng thực hiện đặt chỗ (Module A). |
| `vehicle_id` | `BIGINT UNSIGNED` | NO | - | **FK** $\rightarrow$ `vehicles(vehicle_id)` | Phương tiện đăng ký sạc; dùng kiểm tra tương thích với loại cổng của đầu sạc (Module A). |
| `charge_point_id` | `BIGINT UNSIGNED` | NO | - | **FK** $\rightarrow$ `charge_points(charge_point_id)` | Đầu sạc cụ thể được giữ chỗ (Module B). |
| `start_at` | `DATETIME` | NO | - | - | Thời điểm bắt đầu giữ chỗ dự kiến (theo múi giờ hệ thống). |
| `end_at` | `DATETIME` | NO | - | `CHECK (end_at > start_at)` | Thời điểm kết thúc giữ chỗ dự kiến. |
| `status` | `ENUM('PENDING','CONFIRMED','CHECKED_IN','COMPLETED','CANCELLED','EXPIRED')` | NO | `'PENDING'` | - | Trạng thái hiện tại của lịch đặt chỗ. |
| `cancel_reason` | `VARCHAR(255)` | YES | `NULL` | - | Lý do hủy lịch đặt (bắt buộc nhập khi chuyển sang `CANCELLED`). |
| `created_at` | `DATETIME` | NO | `CURRENT_TIMESTAMP` | - | Thời điểm khởi tạo yêu cầu đặt chỗ. |
| `updated_at` | `DATETIME` | NO | `CURRENT_TIMESTAMP` | `ON UPDATE CURRENT_TIMESTAMP` | Thời điểm cập nhật bản ghi gần nhất. |

* **Chỉ mục (Index) đề xuất:** `idx_res_cp_time (charge_point_id, status, start_at, end_at)` nhằm tối ưu tốc độ truy vấn kiểm tra trùng lịch.

---

### 2.2. Bảng `reservation_status_history` (Lịch sử trạng thái đặt chỗ)
* **Mục đích:** Đảm bảo tính minh bạch, lưu vết mọi thay đổi trạng thái của `reservations` (không xóa cứng dữ liệu).
* **Khóa chính (PK):** `history_id`

| Tên cột | Kiểu dữ liệu (MySQL 8.4) | Null | Mặc định | Ràng buộc / Khóa | Mô tả chi tiết & Quy tắc nghiệp vụ |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `history_id` | `BIGINT UNSIGNED` | NO | `AUTO_INCREMENT` | **PK** | Mã định danh bản ghi lịch sử trạng thái. |
| `reservation_id` | `BIGINT UNSIGNED` | NO | - | **FK** $\rightarrow$ `reservations(reservation_id)` | Lịch đặt chỗ tương ứng (`ON DELETE RESTRICT`). |
| `old_status` | `VARCHAR(20)` | YES | `NULL` | - | Trạng thái trước khi thay đổi (`NULL` đối với bản ghi khởi tạo đầu tiên). |
| `new_status` | `VARCHAR(20)` | NO | - | - | Trạng thái mới được thiết lập. |
| `changed_by` | `BIGINT UNSIGNED` | YES | `NULL` | **FK** $\rightarrow$ `users(user_id)` | Tài khoản thực hiện thay đổi (khách hàng, nhân viên trạm; `NULL` nếu hệ thống tự động hủy quá hạn). |
| `note` | `VARCHAR(255)` | YES | `NULL` | - | Ghi chú diễn giải nguyên nhân thay đổi trạng thái. |
| `changed_at` | `DATETIME` | NO | `CURRENT_TIMESTAMP` | - | Mốc thời gian ghi nhận thay đổi trạng thái. |

---

### 2.3. Bảng `charging_sessions` (Phiên sạc thực tế)
* **Mục đích:** Ghi nhận quá trình cung cấp điện năng thực tế cho xe, thời gian sạc và tổng điện năng tiêu thụ.
* **Khóa chính (PK):** `session_id`

| Tên cột | Kiểu dữ liệu (MySQL 8.4) | Null | Mặc định | Ràng buộc / Khóa | Mô tả chi tiết & Quy tắc nghiệp vụ |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `session_id` | `BIGINT UNSIGNED` | NO | `AUTO_INCREMENT` | **PK** | Mã định danh duy nhất của phiên sạc. |
| `session_code` | `VARCHAR(30)` | NO | - | `UNIQUE` | Mã phiên sạc hiển thị trên hóa đơn và ứng dụng (VD: `SES-20261201-0001`). |
| `reservation_id` | `BIGINT UNSIGNED` | YES | `NULL` | **FK** $\rightarrow$ `reservations(reservation_id)`, `UNIQUE` | Liên kết `1 - 0..1` với lịch đặt chỗ. Cho phép `NULL` nếu khách sạc trực tiếp không qua đặt trước. |
| `user_id` | `BIGINT UNSIGNED` | NO | - | **FK** $\rightarrow$ `users(user_id)` | Khách hàng thực hiện phiên sạc (Module A). |
| `vehicle_id` | `BIGINT UNSIGNED` | NO | - | **FK** $\rightarrow$ `vehicles(vehicle_id)` | Xe thực tế đang được sạc (Module A). |
| `charge_point_id` | `BIGINT UNSIGNED` | NO | - | **FK** $\rightarrow$ `charge_points(charge_point_id)` | Đầu sạc cấp điện cho phiên sạc (Module B). |
| `started_at` | `DATETIME` | NO | - | - | Thời điểm bắt đầu cắm sạc và đóng mạch cấp điện. |
| `ended_at` | `DATETIME` | YES | `NULL` | `CHECK (ended_at IS NULL OR ended_at >= started_at)` | Thời điểm ngắt sạc và kết thúc phiên (`NULL` khi phiên đang chạy). |
| `meter_start_kwh` | `DECIMAL(10,3)` | NO | - | `CHECK (meter_start_kwh >= 0)` | Chỉ số công tơ điện tại thời điểm bắt đầu phiên (đơn vị: kWh). |
| `meter_end_kwh` | `DECIMAL(10,3)` | YES | `NULL` | `CHECK (meter_end_kwh IS NULL OR meter_end_kwh >= meter_start_kwh)` | Chỉ số công tơ điện tại thời điểm kết thúc phiên (đơn vị: kWh). |
| `total_energy_kwh` | `DECIMAL(10,3)` | YES | `NULL` | `CHECK (total_energy_kwh IS NULL OR total_energy_kwh >= 0)` | Tổng điện năng tiêu thụ (`meter_end_kwh - meter_start_kwh`), được chốt khi kết thúc phiên. |
| `status` | `ENUM('ACTIVE','COMPLETED','INTERRUPTED','FAILED')` | NO | `'ACTIVE'` | - | Trạng thái vận hành của phiên sạc. |
| `stop_reason` | `VARCHAR(100)` | YES | `NULL` | - | Lý do dừng phiên (VD: `USER_STOP`, `FULL_BATTERY`, `EMERGENCY_STOP`, `POWER_FAULT`). |

---

### 2.4. Bảng `meter_readings` (Chỉ số công tơ điện theo thời gian)
* **Mục đích:** Lưu trữ dữ liệu đo lường chi tiết trong suốt phiên sạc để đối soát điện năng và tính tiền theo biểu giá bậc thang/khung giờ.
* **Khóa chính (PK):** `reading_id`

| Tên cột | Kiểu dữ liệu (MySQL 8.4) | Null | Mặc định | Ràng buộc / Khóa | Mô tả chi tiết & Quy tắc nghiệp vụ |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `reading_id` | `BIGINT UNSIGNED` | NO | `AUTO_INCREMENT` | **PK** | Mã định danh bản ghi đo chỉ số công tơ. |
| `session_id` | `BIGINT UNSIGNED` | NO | - | **FK** $\rightarrow$ `charging_sessions(session_id)` | Phiên sạc đang được đo lường. |
| `measured_at` | `DATETIME` | NO | - | - | Mốc thời gian ghi nhận chỉ số công tơ. |
| `cumulative_kwh` | `DECIMAL(10,3)` | NO | - | `CHECK (cumulative_kwh >= 0)` | Chỉ số điện năng tích lũy tại thời điểm đo (không được nhỏ hơn bản ghi liền trước cùng phiên). |
| `instant_power_kw` | `DECIMAL(7,2)` | YES | `NULL` | `CHECK (instant_power_kw IS NULL OR instant_power_kw >= 0)` | Công suất sạc tức thời tại thời điểm đo (kW), hỗ trợ đối chiếu với Module E. |
| `source` | `ENUM('METER','SIMULATOR','MANUAL')` | NO | `'SIMULATOR'` | - | Nguồn sinh dữ liệu đo lường. |

---

## 3. Quy tắc nghiệp vụ & Điều kiện chống đặt trùng

1. **Điều kiện xung đột khoảng thời gian (Time Overlap Check):**
   Một đầu sạc (`charge_point_id`) chỉ được nhận đặt chỗ nếu không tồn tại bất kỳ đặt chỗ nào còn hiệu lực (`status IN ('PENDING', 'CONFIRMED', 'CHECKED_IN')`) có khoảng thời gian giao với khoảng thời gian yêu cầu mới $[T_{\text{start}}, T_{\text{end}}]$:
   $$\text{existing.start\_at} < T_{\text{end}} \quad \text{AND} \quad \text{existing.end\_at} > T_{\text{start}}$$
2. **Xử lý giao dịch đồng thời (Concurrency Control với InnoDB):**
   * Khi có nhiều yêu cầu đặt cùng một đầu sạc tại một thời điểm, hệ thống thực thi trong một `TRANSACTION`:
   * Thực hiện khóa dòng dữ liệu của đầu sạc tại Module B bằng câu lệnh `SELECT status FROM charge_points WHERE charge_point_id = ? FOR UPDATE` để tuần tự hóa các giao dịch trên cùng một cổng sạc.
   * Sau khi khóa thành công, kiểm tra trạng thái hoạt động của đầu sạc, kiểm tra tương thích đầu nối (`vehicle_connector_compatibility` ở Module A), kiểm tra điều kiện giao nhau thời gian trên `reservations`, rồi mới `INSERT` bản ghi mới và `COMMIT`.
3. **Tính toàn vẹn dữ liệu phiên sạc & công tơ:**
   * Không cho phép xóa vật lý (`DELETE`) các bản ghi đặt chỗ và phiên sạc đã phát sinh để đảm bảo dữ liệu kiểm toán.
   * Khi kết thúc phiên sạc, `meter_end_kwh` bắt buộc lớn hơn hoặc bằng `meter_start_kwh`. Mọi bản ghi `meter_readings` của phiên phải có `measured_at` nằm trong khoảng `[started_at, ended_at]` và `cumulative_kwh` đơn điệu không giảm.

---

## 4. Tổng hợp liên kết liên Module

* **Module C nhận khóa ngoại (FK) từ:**
  * **Module A (`users`, `vehicles`):** Xác định chủ sở hữu và phương tiện cho cả lịch đặt chỗ lẫn phiên sạc; ghi nhận người thay đổi trạng thái trong `reservation_status_history`.
  * **Module B (`charge_points`):** Xác định đầu sạc cụ thể được giữ chỗ hoặc đang cấp điện.
* **Module C cung cấp khóa chính (PK) cho:**
  * **Module D (`invoices`):** Tham chiếu `charging_sessions(session_id)` theo quan hệ `1 - 1` để lập hóa đơn thanh toán sau khi kết thúc phiên sạc.
  * **Module E (`power_allocations`):** Tham chiếu `charging_sessions(session_id)` theo quan hệ `1 - N` để phân bổ công suất theo từng khung 15 phút cho các phiên đang hoạt động (`ACTIVE`).

---

## 5. Sơ đồ ERD Module C (Mermaid)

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
        VARCHAR old_status
        VARCHAR new_status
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
