-- Truy vấn chỉ đọc. Các truy vấn vi phạm phải trả về 0 dòng.
SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;
SET time_zone = '+00:00';

-- 1. Xe mặc định đang hoạt động trùng theo chủ xe.
SELECT user_id, COUNT(*) AS tong_so
FROM vehicles WHERE is_default = 1 AND is_active = 1 AND deleted_at IS NULL
GROUP BY user_id HAVING COUNT(*) > 1;

-- 2. Nhiều đầu nối chính trên một xe.
SELECT vehicle_id, COUNT(*) AS tong_so
FROM vehicle_connector_compatibility WHERE is_primary = 1
GROUP BY vehicle_id HAVING COUNT(*) > 1;

-- 3. Xe đang hoạt động chưa có đầu nối hoạt động.
SELECT v.vehicle_id FROM vehicles v
WHERE v.is_active = 1 AND v.deleted_at IS NULL AND NOT EXISTS (
    SELECT 1 FROM vehicle_connector_compatibility c
    JOIN connector_types t ON t.connector_type_id = c.connector_type_id
    WHERE c.vehicle_id = v.vehicle_id AND t.is_active = 1
);

-- 4. Tài khoản đang hoạt động dùng vai trò đã ngừng cấp.
SELECT u.user_id, u.role_id FROM users u JOIN roles r ON r.role_id = u.role_id
WHERE u.status = 'ACTIVE' AND u.deleted_at IS NULL AND r.is_active = 0;

-- 5. Đầu nối ngừng hỗ trợ vẫn được khai báo cho xe đang hoạt động.
SELECT c.vehicle_id, c.connector_type_id FROM vehicle_connector_compatibility c
JOIN vehicles v ON v.vehicle_id = c.vehicle_id
JOIN connector_types t ON t.connector_type_id = c.connector_type_id
WHERE v.is_active = 1 AND v.deleted_at IS NULL AND t.is_active = 0;

-- 6. Danh mục để đối chiếu sau khi chạy dữ liệu danh mục.
SELECT code, name, is_active FROM roles ORDER BY code;
SELECT code, name, current_type, is_active FROM connector_types ORDER BY code;

-- 7. Tra cứu xe và đầu nối tương thích.
SELECT v.vehicle_id, v.brand, v.model, t.code, c.is_primary,
       c.requires_adapter, c.max_supported_power_kw
FROM vehicles v JOIN vehicle_connector_compatibility c ON c.vehicle_id = v.vehicle_id
JOIN connector_types t ON t.connector_type_id = c.connector_type_id
WHERE v.is_active = 1 AND v.deleted_at IS NULL AND t.is_active = 1
ORDER BY v.vehicle_id, c.is_primary DESC, t.code;
