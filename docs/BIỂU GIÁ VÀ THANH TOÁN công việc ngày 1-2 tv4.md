# THIẾT KẾ CƠ SỞ DỮ LIỆU - MODULE D: BIỂU GIÁ VÀ THANH TOÁN
**Dự án:** ChargeFlow — Hệ thống quản lý trạm sạc xe điện và điều phối công suất sạc  
**Hệ quản trị CSDL:** MySQL 8.4 LTS (Storage Engine: InnoDB)  
**Người phụ trách:** Thành viên 4  

---

## 1. Danh sách bảng và chức năng (Đầu ra Ngày 1)

Module D gồm **4 bảng** quản lý cơ chế định giá điện theo khung giờ, lập hóa đơn tính tiền theo sản lượng điện tiêu thụ thực tế và ghi nhận các giao dịch thanh toán:

1. **`tariffs` (Biểu giá sạc):** Lưu trữ danh mục các gói/bộ biểu giá áp dụng cho trạm sạc hoặc loại đầu nối (ví dụ: biểu giá sạc nhanh DC, biểu giá sạc tiêu chuẩn AC, biểu giá theo khu vực/trạm), quản lý trạng thái kích hoạt và phiên bản biểu giá.
2. **`tariff_periods` (Khung giờ và đơn giá chi tiết):** Lưu trữ các khung giờ áp dụng giá trong ngày (giờ thấp điểm, giờ bình thường, giờ cao điểm) kèm đơn giá trên mỗi kWh (`price_per_kwh`), phí cố định/phí chờ (nếu có) và khoảng thời gian hiệu lực (`valid_from`, `valid_to`).
3. **`invoices` (Hóa đơn sạc điện):** Lưu trữ thông tin quyết toán chi phí cho mỗi phiên sạc (`charging_sessions`), bao gồm tổng điện năng tiêu thụ, **ảnh chụp đơn giá/phiên bản biểu giá đã áp dụng tại thời điểm xuất hóa đơn** (snapshot), thuế VAT, tổng tiền phải trả và trạng thái thanh toán.
4. **`payments` (Giao dịch thanh toán):** Lưu trữ lịch sử các lần thanh toán cho hóa đơn (hỗ trợ thanh toán 1 lần hoặc nhiều lần/tách phương thức thanh toán), phương thức thanh toán, mã giao dịch đối soát và trạng thái giao dịch.

---

## 2. Chi tiết thuộc tính, Kiểu dữ liệu, PK/FK & Ràng buộc (Đầu ra Ngày 2)

Thiết kế tuân thủ chuẩn **MySQL 8.4 (InnoDB)**, sử dụng kiểu `DECIMAL` cho tiền tệ, thuế suất, đơn giá và sản lượng điện năng; sử dụng `DATETIME` và `TIME` cho các mốc thời gian.

### 2.1. Bảng `tariffs`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `tariff_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh duy nhất của biểu giá. |
| `tariff_code` | `VARCHAR(30)` | `UNIQUE`, `NOT NULL` | Mã biểu giá quản lý nội bộ (VD: `TRF-DC-HN-V1`). |
| `tariff_name` | `VARCHAR(100)` | `NOT NULL` | Tên gói biểu giá hiển thị (VD: *Biểu giá sạc nhanh DC khu vực nội thành*). |
| `station_id` | `BIGINT UNSIGNED` | **FK**, `NULL` | Tham chiếu `stations(station_id)` (Module B) – Áp dụng riêng cho 1 trạm (`NULL` nếu là biểu giá chuẩn dùng chung toàn hệ thống). |
| `connector_type_id` | `BIGINT UNSIGNED` | **FK**, `NULL` | Tham chiếu `connector_types(connector_type_id)` (Module A) – Áp dụng theo loại cổng sạc (`NULL` nếu áp dụng chung). |
| `currency` | `CHAR(3)` | `NOT NULL`, Default `'VND'` | Đơn vị tiền tệ áp dụng (chuẩn ISO 4217). |
| `is_active` | `BOOLEAN` | `NOT NULL`, Default `TRUE` | Trạng thái hiệu lực hiện hành của bộ biểu giá. |
| `created_at` | `DATETIME` | `NOT NULL`, Default `CURRENT_TIMESTAMP` | Thời điểm tạo biểu giá. |
| `updated_at` | `DATETIME` | `NOT NULL`, `ON UPDATE CURRENT_TIMESTAMP` | Thời điểm cập nhật gần nhất. |

### 2.2. Bảng `tariff_periods`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `tariff_period_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh duy nhất của khung giờ giá. |
| `tariff_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `tariffs(tariff_id)` (`ON DELETE RESTRICT`). |
| `period_name` | `VARCHAR(50)` | `NOT NULL` | Tên khung giờ (VD: `'OFF_PEAK'` - Thấp điểm, `'NORMAL'` - Bình thường, `'PEAK'` - Cao điểm). |
| `start_time` | `TIME` | `NOT NULL` | Giờ bắt đầu khung giá trong ngày (VD: `00:00:00`, `17:00:00`). |
| `end_time` | `TIME` | `NOT NULL`, `CHECK (end_time > start_time)` | Giờ kết thúc khung giá trong ngày (VD: `04:00:00`, `20:00:00`; khung qua đêm tách thành 2 đoạn `22:00:00–23:59:59` và `00:00:00–04:00:00`). |
| `price_per_kwh` | `DECIMAL(12,2)` | `NOT NULL`, `CHECK (price_per_kwh >= 0)` | Đơn giá điện năng tính trên 1 kWh trong khung giờ này. |
| `idle_fee_per_min` | `DECIMAL(10,2)` | `NOT NULL`, Default `0.00`, `CHECK (idle_fee_per_min >= 0)` | Phí chiếm chỗ sau khi sạc đầy (nếu có). |
| `valid_from` | `DATETIME` | `NOT NULL` | Ngày giờ bắt đầu có hiệu lực của mức giá này. |
| `valid_to` | `DATETIME` | `NULL`, `CHECK (valid_to IS NULL OR valid_to > valid_from)` | Ngày giờ hết hiệu lực (`NULL` nếu đang áp dụng vô thời hạn cho tới khi ra phiên bản giá mới). |

* **Chỉ mục (Index) đề xuất:** `idx_tariff_period_lookup (tariff_id, valid_from, valid_to, start_time, end_time)` để tra cứu nhanh đơn giá hiệu lực theo từng mốc thời gian đo công tơ.

### 2.3. Bảng `invoices`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `invoice_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh duy nhất của hóa đơn. |
| `invoice_number` | `VARCHAR(30)` | `UNIQUE`, `NOT NULL` | Số hóa đơn duy nhất để xuất cho khách và kế toán (VD: `INV-20261201-0001`). |
| `session_id` | `BIGINT UNSIGNED` | **FK**, `UNIQUE`, `NOT NULL` | Tham chiếu `charging_sessions(session_id)` (Module C, Quan hệ `1 - 1`, `ON DELETE RESTRICT`). |
| `user_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `users(user_id)` (Module A) – Chủ tài khoản thanh toán hóa đơn. |
| `applied_tariff_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `tariffs(tariff_id)` (`ON DELETE RESTRICT`) – Lưu vết bộ biểu giá đã dùng khi lập hóa đơn. |
| `total_kwh` | `DECIMAL(10,3)` | `NOT NULL`, `CHECK (total_kwh >= 0)` | Tổng sản lượng điện năng chốt từ phiên sạc (`charging_sessions.total_energy_kwh`). |
| `applied_unit_price_avg` | `DECIMAL(12,2)` | `NOT NULL`, `CHECK (applied_unit_price_avg >= 0)` | Đơn giá bình quân thực tế đã áp dụng tại thời điểm xuất hóa đơn (bảo toàn lịch sử giá). |
| `pricing_breakdown_json` | `JSON` | `NOT NULL` | Bản chụp (snapshot) chi tiết từng khung giờ đã sạc: `[{tariff_period_id, period_name, kwh, unit_price, amount}]`. |
| `energy_amount` | `DECIMAL(14,2)` | `NOT NULL`, `CHECK (energy_amount >= 0)` | Thành tiền điện năng tiêu thụ trước thuế. |
| `idle_fee_amount` | `DECIMAL(14,2)` | `NOT NULL`, Default `0.00`, `CHECK (idle_fee_amount >= 0)` | Tổng phí chiếm chỗ quá giờ (nếu phát sinh). |
| `tax_rate` | `DECIMAL(5,2)` | `NOT NULL`, Default `8.00`, `CHECK (tax_rate >= 0)` | Thuế suất VAT (%) tại thời điểm xuất hóa đơn. |
| `tax_amount` | `DECIMAL(14,2)` | `NOT NULL`, `CHECK (tax_amount >= 0)` | Tiền thuế VAT = `ROUND((energy_amount + idle_fee_amount) * tax_rate / 100, 2)`. |
| `total_amount` | `DECIMAL(14,2)` | `NOT NULL`, `CHECK (total_amount >= 0)` | Tổng số tiền thanh toán cuối cùng (`energy_amount + idle_fee_amount + tax_amount`). |
| `status` | `ENUM('UNPAID','PARTIALLY_PAID','PAID','CANCELLED','REFUNDED')` | `NOT NULL`, Default `'UNPAID'` | Trạng thái thanh toán của hóa đơn. |
| `issued_at` | `DATETIME` | `NOT NULL`, Default `CURRENT_TIMESTAMP` | Thời điểm phát hành hóa đơn. |
| `paid_at` | `DATETIME` | `NULL` | Thời điểm hóa đơn được thanh toán đủ (`status = 'PAID'`). |

### 2.4. Bảng `payments`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `payment_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh duy nhất của giao dịch thanh toán. |
| `payment_code` | `VARCHAR(40)` | `UNIQUE`, `NOT NULL` | Mã giao dịch nội bộ hệ thống (VD: `PAY-20261201-0001`). |
| `invoice_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `invoices(invoice_id)` (Quan hệ `1 - N`, `ON DELETE RESTRICT`). |
| `user_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `users(user_id)` (Module A) – Người thực hiện thanh toán. |
| `amount` | `DECIMAL(14,2)` | `NOT NULL`, `CHECK (amount > 0)` | Số tiền thanh toán trong giao dịch này (phải lớn hơn 0). |
| `payment_method` | `ENUM('WALLET','BANK_TRANSFER','CREDIT_CARD','QR_CODE','CASH')` | `NOT NULL` | Phương thức thanh toán. |
| `transaction_ref` | `VARCHAR(100)` | `UNIQUE`, `NULL` | Mã tham chiếu giao dịch từ ngân hàng/cổng thanh toán (chống ghi nhận trùng giao dịch). |
| `status` | `ENUM('PENDING','SUCCESS','FAILED','REFUNDED')` | `NOT NULL`, Default `'PENDING'` | Trạng thái xử lý giao dịch. |
| `paid_at` | `DATETIME` | `NULL` | Thời điểm giao dịch thanh toán thành công (`status = 'SUCCESS'`). |
| `created_at` | `DATETIME` | `NOT NULL`, Default `CURRENT_TIMESTAMP` | Thời điểm khởi tạo yêu cầu thanh toán. |

---

## 3. Quy tắc nghiệp vụ & Cơ chế bảo toàn lịch sử giá (Trọng tâm Module D)

### 3.1. Cơ chế tính tiền theo kWh và khung giờ (`tariff_periods` & `meter_readings`)
1. **Phân tách điện năng theo từng lát cắt thời gian:**
   Khi phiên sạc (`charging_sessions`) kết thúc, Stored Procedure lập hóa đơn (`sp_generate_invoice`) đọc chuỗi bản ghi từ `meter_readings` (Module C) theo thứ tự `measured_at` tăng dần. Với hai mốc đo liên tiếp $t_{i-1}$ và $t_i$:
   $$\Delta \text{kWh}_i = \text{cumulative\_kwh}_i - \text{cumulative\_kwh}_{i-1}$$
   Hệ thống đối chiếu mốc thời gian $t_i$ với bảng `tariff_periods` (thỏa mãn `valid_from <= t_i` và `(valid_to IS NULL OR t_i < valid_to)`, đồng thời `TIME(t_i) >= start_time AND TIME(t_i) < end_time`) để lấy đúng `price_per_kwh` của khung giờ đó và cộng dồn thành tiền.
2. **Chống chồng lấn khung giờ trên cùng biểu giá:**
   Trên cùng một `tariff_id`, hai bản ghi `tariff_periods` có khoảng ngày hiệu lực `[valid_from, valid_to]` giao nhau không được phép có khung giờ `[start_time, end_time]` chồng lấn nhau (kiểm soát qua Trigger `BEFORE INSERT / BEFORE UPDATE` trên `tariff_periods`).

### 3.2. Cơ chế giữ lại đơn giá đã áp dụng cho hóa đơn cũ (Price Versioning & Snapshot)
Để đáp ứng tuyệt đối quy tắc *"Hóa đơn phải lưu lại đơn giá/phiên bản biểu giá đã áp dụng để tránh thay đổi lịch sử khi biểu giá được cập nhật"* (Test case **T06**):
1. **Không sửa đè giá cũ (Append-only Pricing History):** Khi quản trị viên thay đổi bảng giá, hệ thống không chạy lệnh `UPDATE` sửa trực tiếp cột `price_per_kwh` của bản ghi đang có hóa đơn tham chiếu, mà chốt `valid_to = NOW()` cho dòng cũ và `INSERT` một dòng `tariff_periods` mới với `valid_from = NOW()`.
2. **Đóng băng giá trị trên Hóa đơn (Immutable Snapshot):** Bảng `invoices` lưu cứng các giá trị đã tính toán tại thời điểm phát hành (`total_kwh`, `applied_unit_price_avg`, `energy_amount`, `tax_rate`, `total_amount`) cùng chi tiết từng khung giờ vào cột `pricing_breakdown_json`. Do đó, mọi thay đổi trên `tariffs` hoặc `tariff_periods` về sau **không bao giờ** làm thay đổi số tiền của các hóa đơn đã lập trước đó.

### 3.3. Toàn vẹn giao dịch lập hóa đơn & Thanh toán (ACID & Cross-row)
1. **Giao dịch nguyên tử (Test case T08):** Stored Procedure `sp_generate_invoice` bọc toàn bộ quá trình tính kWh theo khung giờ và `INSERT` vào `invoices` trong một `TRANSACTION`; nếu xảy ra lỗi (thiếu khung giờ giá, phiên chưa `COMPLETED`, hoặc đã tồn tại hóa đơn cho `session_id`) sẽ tự động `ROLLBACK` hoàn toàn.
2. **Kiểm soát thanh toán nhiều lần (`invoices` 1-N `payments`):** Tổng số tiền các giao dịch có `status = 'SUCCESS'` trong bảng `payments` của cùng một `invoice_id` không được vượt quá `invoices.total_amount`. Khi tổng tiền thanh toán thành công bằng `total_amount`, Trigger `AFTER INSERT / AFTER UPDATE` trên `payments` tự động cập nhật `invoices.status = 'PAID'` và `invoices.paid_at = NOW()`.
3. **Không xóa cứng:** Áp dụng `ON DELETE RESTRICT` cho toàn bộ khóa ngoại; hóa đơn và giao dịch thanh toán chỉ được chuyển sang trạng thái `'CANCELLED'` hoặc `'REFUNDED'`.

---

## 4. Liên kết liên module & Sơ đồ ERD Module D

* **Liên kết đầu vào (Module D nhận FK từ module khác):**
  * `stations (1) ── (N) tariffs` *(Module B - Hạ tầng trạm sạc)*
  * `connector_types (1) ── (N) tariffs` *(Module A - Loại đầu nối)*
  * `charging_sessions (1) ── (1) invoices` *(Module C - Phiên sạc)*
  * `users (1) ── (N) invoices` và `users (1) ── (N) payments` *(Module A - Tài khoản)*
* **Liên kết nội bộ Module D:**
  * `tariffs (1) ── (N) tariff_periods`
  * `invoices (1) ── (N) payments`

```mermaid
erDiagram
    stations ||--o{ tariffs : "applies_to"
    connector_types ||--o{ tariffs : "applies_to"
    tariffs ||--o{ tariff_periods : "defines_periods"

    charging_sessions ||--|| invoices : "billed_in"
    users ||--o{ invoices : "owns"
    tariffs ||--o{ invoices : "referenced_by"

    invoices ||--o{ payments : "settled_by"
    users ||--o{ payments : "executes"

    tariffs {
        BIGINT tariff_id PK
        VARCHAR tariff_code UK
        VARCHAR tariff_name
        BIGINT station_id FK
        BIGINT connector_type_id FK
        CHAR currency
        BOOLEAN is_active
        DATETIME created_at
        DATETIME updated_at
    }

    tariff_periods {
        BIGINT tariff_period_id PK
        BIGINT tariff_id FK
        VARCHAR period_name
        TIME start_time
        TIME end_time
        DECIMAL price_per_kwh
        DECIMAL idle_fee_per_min
        DATETIME valid_from
        DATETIME valid_to
    }

    invoices {
        BIGINT invoice_id PK
        VARCHAR invoice_number UK
        BIGINT session_id FK
        BIGINT user_id FK
        BIGINT applied_tariff_id FK
        DECIMAL total_kwh
        DECIMAL applied_unit_price_avg
        JSON pricing_breakdown_json
        DECIMAL energy_amount
        DECIMAL idle_fee_amount
        DECIMAL tax_rate
        DECIMAL tax_amount
        DECIMAL total_amount
        ENUM status
        DATETIME issued_at
        DATETIME paid_at
    }

    payments {
        BIGINT payment_id PK
        VARCHAR payment_code UK
        BIGINT invoice_id FK
        BIGINT user_id FK
        DECIMAL amount
        ENUM payment_method
        VARCHAR transaction_ref UK
        ENUM status
        DATETIME paid_at
        DATETIME created_at
    }
```
