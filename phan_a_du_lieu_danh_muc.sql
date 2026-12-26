-- Danh mục dùng chung. Có thể chạy lại, giữ nguyên bản ghi đã có cùng code.
SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;
SET time_zone = '+00:00';
START TRANSACTION;
INSERT INTO roles (code, name, description) VALUES
    ('DRIVER', 'Tài xế', 'Sử dụng dịch vụ sạc'),
    ('STATION_OWNER', 'Chủ trạm', 'Quản lý trạm thuộc phạm vi được cấp'),
    ('OPERATOR', 'Nhân viên vận hành', 'Theo dõi vận hành trạm'),
    ('ADMIN', 'Quản trị viên', 'Quản trị hệ thống')
ON DUPLICATE KEY UPDATE code = roles.code;
INSERT INTO connector_types (code, name, current_type, standard_name) VALUES
    ('TYPE_2', 'Type 2', 'AC', 'IEC 62196-2'),
    ('CCS2', 'CCS Combo 2', 'DC', 'IEC 62196-3'),
    ('CCS1', 'CCS Combo 1', 'DC', 'IEC 62196-3'),
    ('CHADEMO', 'CHAdeMO', 'DC', NULL),
    ('NACS', 'NACS', 'AC_DC', 'SAE J3400'),
    ('GBT_AC', 'GB/T AC', 'AC', NULL),
    ('GBT_DC', 'GB/T DC', 'DC', NULL)
ON DUPLICATE KEY UPDATE code = connector_types.code;
COMMIT;
