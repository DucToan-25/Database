# THIẾT KẾ CƠ SỞ DỮ LIỆU - MODULE D: BIỂU GIÁ VÀ THANH TOÁN
**Dự án:** ChargeFlow — Hệ thống quản lý trạm sạc xe điện và điều phối công suất sạc  
**Hệ quản trị CSDL:** MySQL 8.4 LTS (Storage Engine: InnoDB)  
**Người phụ trách:** Thành viên 4  

---

## 1. Danh sách bảng và chức năng (Đầu ra Ngày 1)

Module D gồm **4 bảng** quản lý xuyên suốt cơ chế định giá điện theo khung giờ, lập hóa đơn quyết toán theo sản lượng thực tế, bảo toàn lịch sử đơn giá và xử lý giao dịch thanh toán (bao gồm thanh toán một phần và hoàn tiền):

1. **`tariffs` (Biểu giá sạc):** Lưu trữ danh mục các gói/bộ biểu giá áp dụng cho trạm sạc (`station_id`) hoặc loại đầu nối (`connector_type_id`), quản lý đơn vị tiền tệ và trạng thái hiệu lực hiện hành.
2. **`tariff_periods` (Khung giờ và đơn giá chi tiết):** Lưu trữ các khung giờ áp dụng giá trong ngày (thấp điểm, bình thường, cao điểm) kèm đơn giá trên mỗi kWh (`price_per_kwh`), phí chiếm chỗ quá giờ (`idle_fee_per_min`) và khoảng thời gian hiệu lực (`valid_from`, `valid_to`).
3. **`invoices` (Hóa đơn sạc điện):** Lưu trữ thông tin quyết toán chi phí cho mỗi phiên sạc (`charging_sessions`), bao gồm tổng sản lượng điện, **bản chụp (snapshot) đơn giá và chi tiết từng lát cắt khung giờ đã áp dụng tại thời điểm xuất hóa đơn**, thuế VAT, tổng tiền phải trả và trạng thái thanh toán (`UNPAID`, `PARTIALLY_PAID`, `PAID`, `CANCELLED`, `REFUNDED`).
4. **`payments` (Giao dịch thanh toán & hoàn tiền):** Lưu trữ lịch sử các giao dịch thu tiền và hoàn tiền gắn với hóa đơn, hỗ trợ thanh toán nhiều lần (một phần), lưu mã tham chiếu cổng thanh toán và phân biệt rõ người thanh toán thực tế với chủ hóa đơn.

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
| `created_at` | `DATETIME` | `NOT NULL`, Default `CURRENT_TIMESTAMP` | Thời điểm khởi tạo biểu giá. |
| `updated_at` | `DATETIME` | `NOT NULL`, Default `CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP` | Thời điểm cập nhật gần nhất (khởi tạo mặc định bằng `CURRENT_TIMESTAMP`). |

* **Chỉ mục (Index) đề xuất:** `idx_tariffs_lookup (station_id, connector_type_id, is_active)` để định tuyến biểu giá ưu tiên (ưu tiên biểu giá theo trạm + loại cổng $\rightarrow$ theo trạm $\rightarrow$ theo loại cổng $\rightarrow$ biểu giá mặc định toàn hệ thống).

### 2.2. Bảng `tariff_periods`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `tariff_period_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh duy nhất của khung giờ giá. |
| `tariff_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `tariffs(tariff_id)` (`ON DELETE RESTRICT`). |
| `period_name` | `VARCHAR(50)` | `NOT NULL` | Tên khung giờ (VD: `'OFF_PEAK'` - Thấp điểm, `'NORMAL'` - Bình thường, `'PEAK'` - Cao điểm). |
| `start_time` | `TIME` | `NOT NULL` | Giờ bắt đầu khung giá trong ngày (VD: `00:00:00`, `17:00:00`). |
| `end_time` | `TIME` | `NOT NULL`, `CHECK (end_time > start_time)` | Giờ kết thúc khung giá trong ngày (VD: `04:00:00`, `20:00:00`; khung qua đêm tách thành 2 đoạn `22:00:00–23:59:59` và `00:00:00–04:00:00`). |
| `price_per_kwh` | `DECIMAL(12,2)` | `NOT NULL`, `CHECK (price_per_kwh >= 0)` | Đơn giá điện năng tính trên 1 kWh trong khung giờ này. |
| `idle_fee_per_min` | `DECIMAL(10,2)` | `NOT NULL`, Default `0.00`, `CHECK (idle_fee_per_min >= 0)` | Phí chiếm chỗ sau khi xe đã sạc đầy nhưng chưa rút súng sạc. |
| `valid_from` | `DATETIME` | `NOT NULL` | Ngày giờ bắt đầu có hiệu lực của mức giá này. |
| `valid_to` | `DATETIME` | `NULL`, `CHECK (valid_to IS NULL OR valid_to > valid_from)` | Ngày giờ hết hiệu lực (`NULL` nếu đang áp dụng vô thời hạn cho tới khi ra phiên bản giá mới). |

* **Chỉ mục (Index) đề xuất:** `idx_tariff_period_lookup (tariff_id, valid_from, valid_to, start_time, end_time)`.

### 2.3. Bảng `invoices`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `invoice_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh duy nhất của hóa đơn. |
| `invoice_number` | `VARCHAR(30)` | `UNIQUE`, `NOT NULL` | Số hóa đơn duy nhất xuất cho khách và kế toán (VD: `INV-20261201-0001`). |
| `session_id` | `BIGINT UNSIGNED` | **FK**, `UNIQUE`, `NOT NULL` | Tham chiếu `charging_sessions(session_id)` (Module C, Quan hệ `1 - 1`, `ON DELETE RESTRICT`). |
| `user_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `users(user_id)` (Module A) – **Chủ hóa đơn** (người đứng tên phiên sạc, luôn khớp với `charging_sessions.user_id`). |
| `applied_tariff_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `tariffs(tariff_id)` (`ON DELETE RESTRICT`) – Lưu vết bộ biểu giá đã dùng khi lập hóa đơn. |
| `total_kwh` | `DECIMAL(10,3)` | `NOT NULL`, `CHECK (total_kwh >= 0)` | Tổng sản lượng điện năng chốt từ phiên sạc (`charging_sessions.total_energy_kwh`). |
| `applied_unit_price_avg` | `DECIMAL(12,2)` | `NOT NULL`, `CHECK (applied_unit_price_avg >= 0)` | Đơn giá bình quân thực tế tại thời điểm xuất hóa đơn (`energy_amount / total_kwh`, bằng `0` nếu `total_kwh = 0`). |
| `pricing_breakdown_json` | `JSON` | `NOT NULL` | Bản chụp (snapshot) chi tiết từng đoạn thời gian đã tính tiền: `[{tariff_period_id, period_name, slice_start, slice_end, kwh, unit_price, amount}]`. |
| `energy_amount` | `DECIMAL(14,2)` | `NOT NULL`, `CHECK (energy_amount >= 0)` | Thành tiền điện năng tiêu thụ trước thuế. |
| `idle_fee_amount` | `DECIMAL(14,2)` | `NOT NULL`, Default `0.00`, `CHECK (idle_fee_amount >= 0)` | Tổng phí chiếm chỗ quá giờ (nếu phát sinh). |
| `tax_rate` | `DECIMAL(5,2)` | `NOT NULL`, Default `8.00`, `CHECK (tax_rate >= 0)` | Thuế suất VAT (%) tại thời điểm xuất hóa đơn. |
| `tax_amount` | `DECIMAL(14,2)` | `NOT NULL`, `CHECK (tax_amount >= 0)` | Tiền thuế VAT = `ROUND((energy_amount + idle_fee_amount) * tax_rate / 100, 2)`. |
| `total_amount` | `DECIMAL(14,2)` | `NOT NULL`, `CHECK (total_amount >= 0)` | Tổng số tiền phải thanh toán (`energy_amount + idle_fee_amount + tax_amount`). |
| `status` | `ENUM('UNPAID','PARTIALLY_PAID','PAID','CANCELLED','REFUNDED')` | `NOT NULL`, Default `'UNPAID'` | Trạng thái thanh toán của hóa đơn (`PARTIALLY_PAID`: đã thu một phần; `REFUNDED`: đã hoàn trả toàn bộ tiền đã thu). |
| `issued_at` | `DATETIME` | `NOT NULL`, Default `CURRENT_TIMESTAMP` | Thời điểm phát hành hóa đơn. |
| `paid_at` | `DATETIME` | `NULL` | Thời điểm hóa đơn hoàn tất thanh toán đủ (`status = 'PAID'`). |

### 2.4. Bảng `payments`
| Tên cột | Kiểu dữ liệu | Khóa / Ràng buộc | Mô tả & Quy tắc nghiệp vụ |
| :--- | :--- | :--- | :--- |
| `payment_id` | `BIGINT UNSIGNED` | **PK**, `AUTO_INCREMENT` | Mã định danh duy nhất của giao dịch thanh toán/hoàn tiền. |
| `payment_code` | `VARCHAR(40)` | `UNIQUE`, `NOT NULL` | Mã giao dịch nội bộ hệ thống (VD: `PAY-20261201-0001`, `RFD-20261201-0001`). |
| `invoice_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `invoices(invoice_id)` (Quan hệ `1 - N`, `ON DELETE RESTRICT`). |
| `payer_user_id` | `BIGINT UNSIGNED` | **FK**, `NOT NULL` | Tham chiếu `users(user_id)` (Module A) – **Người thực hiện giao dịch thanh toán** (mặc định là chủ hóa đơn `invoices.user_id`, hoặc tài khoản quản trị/người thanh toán hộ hợp lệ). |
| `payment_type` | `ENUM('CHARGE','REFUND')` | `NOT NULL`, Default `'CHARGE'` | Phân loại dòng tiền: `'CHARGE'` (thu tiền thanh toán hóa đơn), `'REFUND'` (hoàn tiền trả khách). |
| `refund_of_payment_id` | `BIGINT UNSIGNED` | **FK**, `NULL` | Tự tham chiếu `payments(payment_id)` (`ON DELETE RESTRICT`) – Bắt buộc `NOT NULL` khi `payment_type = 'REFUND'` để truy vết giao dịch gốc bị hoàn trả. |
| `amount` | `DECIMAL(14,2)` | `NOT NULL`, `CHECK (amount > 0)` | Giá trị giao dịch (luôn dương `> 0`; chiều cộng/trừ xác định qua `payment_type`). |
| `payment_method` | `ENUM('WALLET','BANK_TRANSFER','CREDIT_CARD','QR_CODE','CASH')` | `NOT NULL` | Phương thức thanh toán/hoàn tiền. |
| `transaction_ref` | `VARCHAR(100)` | `UNIQUE`, `NULL` | Mã tham chiếu đối soát từ ngân hàng/cổng thanh toán (chống ghi nhận trùng webhook). |
| `status` | `ENUM('PENDING','SUCCESS','FAILED')` | `NOT NULL`, Default `'PENDING'` | Trạng thái xử lý giao dịch tại cổng thanh toán. |
| `paid_at` | `DATETIME` | `NULL` | Thời điểm giao dịch thành công (`status = 'SUCCESS'`). |
| `created_at` | `DATETIME` | `NOT NULL`, Default `CURRENT_TIMESTAMP` | Thời điểm khởi tạo yêu cầu giao dịch. |

* **Ràng buộc nội dòng bổ sung trên `payments`:**
  `CHECK ((payment_type = 'CHARGE' AND refund_of_payment_id IS NULL) OR (payment_type = 'REFUND' AND refund_of_payment_id IS NOT NULL))`

---

## 3. Quy tắc nghiệp vụ, Xử lý tình huống biên & Toàn vẹn dữ liệu

### 3.1. Cơ chế tính tiền theo kWh qua ranh giới khung giờ (`tariff_periods` & `meter_readings`)
Để xử lý chính xác trường hợp một khoảng đo công tơ $[t_{i-1}, t_i]$ **băng qua mốc thời gian đổi giá** $t_{\text{boundary}}$ (ví dụ: đo lúc `16:50` và `17:10`, đi qua mốc đổi sang giờ cao điểm `17:00`):
1. **Quy tắc chia nhỏ khoảng đo tại ranh giới khung giá (Boundary Splitting / Linear Interpolation):**
   * Stored Procedure lập hóa đơn (`sp_generate_invoice`) duyệt từng cặp mốc đo liên tiếp $(t_{i-1}, E_{i-1})$ và $(t_i, E_i)$ từ `meter_readings` (với $\Delta E = E_i - E_{i-1}$ và tổng thời lượng $\Delta T = \text{TIMESTAMPDIFF(SECOND}, t_{i-1}, t_i)$).
   * Nếu khoảng $[t_{i-1}, t_i]$ chứa một hoặc nhiều mốc chuyển giao khung giờ $b_1, b_2, \dots, b_k$ từ `tariff_periods`, hệ thống **cắt đoạn thời gian** thành các lát cắt con $[t_{i-1}, b_1], [b_1, b_2], \dots, [b_k, t_i]$.
   * Sản lượng điện của từng lát cắt con $[s_j, e_j]$ được tính theo tỷ lệ thời gian tương ứng:
     $$\Delta E_j = \Delta E \times \frac{\text{TIMESTAMPDIFF(SECOND}, s_j, e_j)}{\Delta T}$$
   * Mỗi lát cắt con $[s_j, e_j]$ nằm trọn trong duy nhất một khung giờ giá nên được nhân với đúng `price_per_kwh` của khung giờ đó, sau đó làm tròn và cộng dồn vào `energy_amount`, đồng thời ghi chi tiết từng lát cắt vào `pricing_breakdown_json`.
   * *Ghi chú vận hành:* Ngoài cơ chế chia tỷ lệ trên, thiết bị đo/bộ mô phỏng được cấu hình gửi thêm một bản tin `meter_readings` đúng tại các mốc đổi khung giờ (VD: `04:00:00`, `17:00:00`, `20:00:00`) để tăng độ chính xác thực tế.
2. **Chống chồng lấn khung giờ trên cùng biểu giá:**
   Trên cùng một `tariff_id`, Trigger `BEFORE INSERT / BEFORE UPDATE` trên `tariff_periods` chặn mọi cặp bản ghi có khoảng ngày hiệu lực `[valid_from, valid_to]` giao nhau mà lại có khung giờ `[start_time, end_time]` chồng lấn.

### 3.2. Bảo toàn lịch sử giá cho hóa đơn cũ (Price Versioning & Immutable Snapshot)
1. **Không ghi đè giá cũ (Append-only Pricing History):** Khi cập nhật giá mới, hệ thống không chạy `UPDATE` sửa cột `price_per_kwh` của dòng `tariff_periods` đang có hiệu lực, mà cập nhật `valid_to = NOW()` cho dòng cũ và `INSERT` dòng mới với `valid_from = NOW()`.
2. **Đóng băng dữ liệu trên Hóa đơn:** Bảng `invoices` lưu cứng `applied_tariff_id`, `applied_unit_price_avg`, `pricing_breakdown_json`, `energy_amount`, `tax_rate`, `total_amount` tại thời điểm xuất hóa đơn. Trigger `BEFORE UPDATE` trên `invoices` khóa không cho sửa đổi các cột tài chính này sau khi hóa đơn đã phát hành (`issued_at IS NOT NULL`), bảo đảm hóa đơn cũ bất biến trước mọi thay đổi biểu giá về sau.

### 3.3. Tuần tự hóa giao dịch, Thanh toán một phần & Hoàn tiền
1. **Tuần tự hóa chống vượt hạn mức khi thanh toán đồng thời (Concurrency Control):**
   * Vì Trigger thuần túy không ngăn được hai transaction chạy song song cùng đọc một tổng cũ trước khi `COMMIT`, mọi thao tác ghi nhận hoặc xác nhận thanh toán thành công đều thực hiện qua Stored Procedure `sp_record_payment` mở `TRANSACTION` và **khóa mức dòng bản ghi hóa đơn cha**:
     ```sql
     SELECT total_amount, status FROM invoices WHERE invoice_id = ? FOR UPDATE;
     ```
   * Sau khi khóa dòng `invoices`, hệ thống tính tổng số tiền đã thanh toán ròng:
     $$\text{NetPaid} = \sum_{\text{CHARGE, SUCCESS}} \text{amount} - \sum_{\text{REFUND, SUCCESS}} \text{amount}$$
   * Đối với giao dịch thu tiền (`payment_type = 'CHARGE'`), hệ thống kiểm tra điều kiện $\text{NetPaid} + \text{new\_amount} \le \text{total\_amount}$ (và `invoices.status IN ('UNPAID', 'PARTIALLY_PAID')`). Nếu vượt quá số tiền còn nợ, giao dịch lập tức bị từ chối (`SIGNAL SQLSTATE '45000'`) và `ROLLBACK`.
2. **Quy tắc thanh toán một phần & Hoàn tiền:**
   * **Thanh toán một phần (`PARTIALLY_PAID`):** Khi $0 < \text{NetPaid} < \text{total\_amount}$, hóa đơn tự động chuyển sang trạng thái `'PARTIALLY_PAID'`, cho phép khách thanh toán phần còn lại ở các giao dịch tiếp theo bằng cùng hoặc khác phương thức thanh toán.
   * **Thanh toán đủ (`PAID`):** Khi $\text{NetPaid} = \text{total\_amount}$, hóa đơn chuyển sang `'PAID'` và ghi nhận `invoices.paid_at = NOW()`.
   * **Hoàn tiền (`REFUND`):** Giao dịch hoàn tiền phải tham chiếu tới một giao dịch thu tiền đã thành công (`refund_of_payment_id` có `payment_type = 'CHARGE'` và `status = 'SUCCESS'`), tổng tiền hoàn cho một giao dịch gốc không vượt quá giá trị giao dịch gốc đó. Khi toàn bộ tiền đã thu của hóa đơn được hoàn trả ($\text{NetPaid} = 0$ sau khi đã từng thu tiền), hóa đơn chuyển sang trạng thái `'REFUNDED'`.
3. **Quan hệ Chủ hóa đơn (`invoices.user_id`) và Người thanh toán (`payments.payer_user_id`):**
   * `invoices.user_id` luôn bằng `charging_sessions.user_id` (người sử dụng dịch vụ sạc, được kiểm tra đồng bộ qua Trigger `BEFORE INSERT` trên `invoices`).
   * `payments.payer_user_id` lưu người trực tiếp trả tiền: mặc định trùng với `invoices.user_id`, hoặc có thể là tài khoản chủ đội xe/người thanh toán hộ được ủy quyền (nhưng không được là người dùng không liên quan trái phép).
4. **Không xóa cứng:** Áp dụng `ON DELETE RESTRICT` trên toàn bộ khóa ngoại của Module D; mọi nghiệp vụ hủy hoặc hoàn trả đều lưu vết trạng thái đầy đủ.

---

## 4. Liên kết liên module & Sơ đồ ERD Module D

* **Liên kết đầu vào (Module D nhận FK từ module khác):**
  * `stations (1) ── (N) tariffs` *(Module B - Hạ tầng trạm sạc)*
  * `connector_types (1) ── (N) tariffs` *(Module A - Loại đầu nối)*
  * `charging_sessions (1) ── (1) invoices` *(Module C - Phiên sạc)*
  * `users (1) ── (N) invoices` *(Chủ hóa đơn - Module A)* và `users (1) ── (N) payments` *(Người thanh toán - Module A)*
* **Liên kết nội bộ Module D:**
  * `tariffs (1) ── (N) tariff_periods`
  * `invoices (1) ── (N) payments`
  * `payments (1) ── (0..N) payments` *(Tự tham chiếu `refund_of_payment_id` cho giao dịch hoàn tiền)*

```mermaid
erDiagram
    stations ||--o{ tariffs : "applies_to"
    connector_types ||--o{ tariffs : "applies_to"
    tariffs ||--o{ tariff_periods : "defines_periods"

    charging_sessions ||--|| invoices : "billed_in"
    users ||--o{ invoices : "owns_invoice"
    tariffs ||--o{ invoices : "referenced_by"

    invoices ||--o{ payments : "settled_by"
    users ||--o{ payments : "pays_as_payer"
    payments ||--o{ payments : "refunds"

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
        BIGINT payer_user_id FK
        ENUM payment_type
        BIGINT refund_of_payment_id FK
        DECIMAL amount
        ENUM payment_method
        VARCHAR transaction_ref UK
        ENUM status
        DATETIME paid_at
        DATETIME created_at
    }
```
