# sơ đồ thực thể liên kết toàn hệ thống ChargeFlow

Bản tổng hợp đề xuất của TV1, ngày 18/12/2026. Sơ đồ gồm 20 bảng mở rộng. Khóa Phân hệ A theo lệnh tạo bảng trong nhánh TV1. Tên khóa Phân hệ C trong sơ đồ là tên đề xuất thống nhất, cần TV3 xác nhận và sửa SQL trước khi ghép. Các khóa ngoài phân hệ A thể hiện theo tài liệu thiết kế của chủ phân hệ, chưa phải kết quả chạy một lược đồ tích hợp.

```mermaid
erDiagram
    roles ||--o{ users : "gán vai trò"
    users ||--o{ vehicles : "sở hữu"
    vehicles ||--o{ vehicle_connector_compatibility : "hỗ trợ"
    connector_types ||--o{ vehicle_connector_compatibility : "xác định"
    stations ||--o{ chargers : "gồm"
    chargers ||--o{ charge_points : "gồm"
    connector_types ||--o{ charge_points : "xác định"
    charge_points ||--o{ maintenance_tickets : "có"
    charge_points ||--o{ charge_point_status_logs : "ghi nhận"
    users ||--o{ maintenance_tickets : "báo cáo"
    users o|--o{ maintenance_tickets : "phân công"
    users o|--o{ charge_point_status_logs : "thay đổi"
    users ||--o{ reservations : "đặt"
    vehicles ||--o{ reservations : "đặt cho"
    charge_points ||--o{ reservations : "đặt tại"
    reservations ||--o{ reservation_status_history : "ghi nhận"
    users o|--o{ reservation_status_history : "thay đổi"
    reservations o|--o| charging_sessions : "có thể đi trước"
    users ||--o{ charging_sessions : "sạc"
    vehicles ||--o{ charging_sessions : "sử dụng"
    charge_points ||--o{ charging_sessions : "phục vụ"
    charging_sessions ||--o{ meter_readings : "được đo bằng"
    stations o|--o{ tariffs : "áp dụng cho"
    connector_types o|--o{ tariffs : "áp dụng cho"
    tariffs ||--o{ tariff_periods : "quy định"
    charging_sessions ||--o| invoices : "lập hóa đơn"
    users ||--o{ invoices : "sở hữu"
    tariffs ||--o{ invoices : "áp dụng"
    invoices ||--o{ payments : "thanh toán bằng"
    users ||--o{ payments : "chi trả"
    payments o|--o{ payments : "hoàn tiền"
    stations ||--o{ smart_charging_profiles : "cấu hình"
    smart_charging_profiles ||--o{ power_allocations : "điều phối"
    charging_sessions ||--o{ power_allocations : "nhận phân bổ"

    roles {
        int role_id PK
    }
    users {
        bigint user_id PK
        int role_id FK
    }
    vehicles {
        bigint vehicle_id PK
        bigint user_id FK
    }
    connector_types {
        int connector_type_id PK
    }
    vehicle_connector_compatibility {
        bigint vehicle_id PK, FK
        int connector_type_id PK, FK
    }
    stations {
        bigint station_id PK
    }
    chargers {
        bigint charger_id PK
        bigint station_id FK
    }
    charge_points {
        bigint charge_point_id PK
        bigint charger_id FK
        int connector_type_id FK
    }
    maintenance_tickets {
        bigint ticket_id PK
        bigint charge_point_id FK
        bigint reported_by FK
        bigint assigned_to FK
    }
    charge_point_status_logs {
        bigint log_id PK
        bigint charge_point_id FK
        bigint changed_by FK
    }
    reservations {
        bigint reservation_id PK
        bigint user_id FK
        bigint vehicle_id FK
        bigint charge_point_id FK
    }
    reservation_status_history {
        bigint status_history_id PK
        bigint reservation_id FK
        bigint changed_by FK
    }
    charging_sessions {
        bigint session_id PK
        bigint reservation_id FK
        bigint user_id FK
        bigint vehicle_id FK
        bigint charge_point_id FK
    }
    meter_readings {
        bigint reading_id PK
        bigint session_id FK
    }
    tariffs {
        bigint tariff_id PK
        bigint station_id FK
        int connector_type_id FK
    }
    tariff_periods {
        bigint tariff_period_id PK
        bigint tariff_id FK
    }
    invoices {
        bigint invoice_id PK
        bigint session_id FK
        bigint user_id FK
        bigint applied_tariff_id FK
    }
    payments {
        bigint payment_id PK
        bigint invoice_id FK
        bigint payer_user_id FK
        bigint refund_of_payment_id FK
    }
    smart_charging_profiles {
        bigint profile_id PK
        bigint station_id FK
    }
    power_allocations {
        bigint allocation_id PK
        bigint session_id FK
        bigint profile_id FK
    }
```

Sơ đồ chỉ thể hiện nhóm kiểu `int` và `bigint`. Hợp đồng SQL yêu cầu `UNSIGNED` ở cả hai đầu FK. `reservation_status_history.status_history_id` và `meter_readings.reading_id` là tên đề xuất thay cho `id` trong tài liệu TV3. `charging_sessions.reservation_id` có thể `NULL` cho phiên không đặt trước và cần `UNIQUE` khi có giá trị. Các liên kết tùy chọn như người xử lý, người đổi trạng thái và phạm vi biểu giá cần chủ phân hệ kiểm tra lại tính cho phép giá trị rỗng khi viết lệnh tạo bảng.

## Phạm vi và giới hạn

Đề xuất tối thiểu 16 bảng loại bốn bảng mở rộng khỏi sơ đồ trên là `reservation_status_history`, `charge_point_status_logs`, `smart_charging_profiles`, `power_allocations`, theo đề xuất của TV5. Nếu tối thiểu chưa có Phân hệ E, ứng dụng vẫn phải bảo đảm giới hạn an toàn của trạm khi cấp điện. Xem [bảng tích hợp và phân loại](tich_hop_phan_a.md) để theo dõi quyết định còn mở.
