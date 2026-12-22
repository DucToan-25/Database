# Hợp đồng khóa (PK/FK Contract) - Module B (TV2: Vi Trung Kiên)

**DBMS:** MySQL 8.4 LTS (InnoDB)

## 1. Khóa chính Module B cung cấp cho các module khác
| Module nhận | Bảng & Cột tham chiếu (FK) | Trỏ về Bảng & Cột (PK) | Kiểu dữ liệu chuẩn |
| :--- | :--- | :--- | :--- |
| TV3 (Module C) | `reservations.charge_point_id` | `charge_points(charge_point_id)` | `BIGINT UNSIGNED` |
| TV5 (Module E) | `smart_charging_profiles.station_id` | `stations(station_id)` | `BIGINT UNSIGNED` |

## 2. Khóa ngoại Module B cần nhận từ Module A (TV1)
| Bảng & Cột ở Module B (FK) | Trỏ về Bảng & Cột ở Module A (PK) | Kiểu dữ liệu dự kiến |
| :--- | :--- | :--- |
| `charge_points.connector_type_id` | `connector_types(connector_type_id)` | `BIGINT UNSIGNED` (chờ TV1 chốt) |
| `maintenance_tickets.reported_by` | `users(user_id)` | `BIGINT UNSIGNED` |
| `maintenance_tickets.assigned_to` | `users(user_id)` | `BIGINT UNSIGNED` |
| `charge_point_status_logs.changed_by` | `users(user_id)` | `BIGINT UNSIGNED` |
