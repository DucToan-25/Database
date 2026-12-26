-- Chỉ dùng trong lược đồ thử nghiệm sau lệnh tạo bảng và dữ liệu danh mục. Chạy một lần trên lược đồ mới.
-- Chuỗi password_hash là dấu vô hiệu hóa, không dùng để đăng nhập.
SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;
SET time_zone = '+00:00';
START TRANSACTION;
INSERT INTO users (role_id, email, password_hash, full_name, status)
SELECT role_id, 'driver.demo@example.invalid', '!TAI_KHOAN_MAU_VO_HIEU_HOA', 'Tài xế mẫu', 'INACTIVE'
FROM roles WHERE code = 'DRIVER';
SET @nguoi_dung_mau_id = (SELECT user_id FROM users WHERE email = 'driver.demo@example.invalid');
INSERT INTO vehicles (user_id, brand, model, model_year, battery_capacity_kwh, max_ac_power_kw, max_dc_power_kw, is_default)
VALUES (@nguoi_dung_mau_id, 'Mẫu', 'Xe điện mẫu', 2025, 60.00, 11.00, 120.00, 1);
SET @xe_mau_id = LAST_INSERT_ID();
INSERT INTO vehicle_connector_compatibility (vehicle_id, connector_type_id, is_primary)
SELECT @xe_mau_id, connector_type_id, 1 FROM connector_types WHERE code = 'TYPE_2';
INSERT INTO vehicle_connector_compatibility (vehicle_id, connector_type_id, is_primary)
SELECT @xe_mau_id, connector_type_id, 0 FROM connector_types WHERE code = 'CCS2';
COMMIT;
