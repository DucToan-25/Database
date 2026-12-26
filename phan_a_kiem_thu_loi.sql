-- Chỉ chạy trên lược đồ thử nghiệm sau lệnh tạo bảng, dữ liệu danh mục và dữ liệu mẫu.
-- Cần quyền CREATE ROUTINE. Thủ tục được xóa sau khi kiểm tra thành công.
DELIMITER $$
CREATE PROCEDURE kiem_thu_rang_buoc_phan_a()
BEGIN
    DECLARE da_chan INT DEFAULT 0;
    DECLARE nguoi_dung_mau BIGINT UNSIGNED;
    DECLARE xe_mau BIGINT UNSIGNED;
    DECLARE vai_tro_tai_xe INT UNSIGNED;
    DECLARE nacs INT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;
    SELECT user_id INTO nguoi_dung_mau FROM users WHERE email = 'driver.demo@example.invalid';
    SELECT vehicle_id INTO xe_mau FROM vehicles WHERE user_id = nguoi_dung_mau AND is_default = 1 LIMIT 1;
    SELECT role_id INTO vai_tro_tai_xe FROM roles WHERE code = 'DRIVER';
    SELECT connector_type_id INTO nacs FROM connector_types WHERE code = 'NACS';
    IF nguoi_dung_mau IS NULL OR xe_mau IS NULL OR vai_tro_tai_xe IS NULL OR nacs IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Thiếu dữ liệu demo hoặc seed';
    END IF;
    START TRANSACTION;
    SET da_chan = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1062 SET da_chan = 1;
        INSERT INTO users (role_id, email, password_hash, full_name)
        VALUES (vai_tro_tai_xe, 'DRIVER.DEMO@example.invalid', '!DEMO', 'Trùng email');
    END;
    IF da_chan = 0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Không chặn email trùng'; END IF;
    SET da_chan = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1062 SET da_chan = 1;
        INSERT INTO vehicles (user_id, brand, model, is_default) VALUES (nguoi_dung_mau, 'Mẫu', 'Trùng', 1);
    END;
    IF da_chan = 0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Không chặn xe mặc định trùng'; END IF;
    SET da_chan = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1062 SET da_chan = 1;
        INSERT INTO vehicle_connector_compatibility (vehicle_id, connector_type_id, is_primary)
        VALUES (xe_mau, nacs, 1);
    END;
    IF da_chan = 0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Không chặn đầu nối chính trùng'; END IF;
    SET da_chan = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 3819 SET da_chan = 1;
        UPDATE vehicles SET battery_capacity_kwh = -1 WHERE vehicle_id = xe_mau;
    END;
    IF da_chan = 0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Không chặn dung lượng âm'; END IF;
    SET da_chan = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1452 SET da_chan = 1;
        UPDATE users SET role_id = 4294967295 WHERE user_id = nguoi_dung_mau;
    END;
    IF da_chan = 0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Không chặn FK sai'; END IF;
    SET da_chan = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1451 SET da_chan = 1;
        DELETE FROM roles WHERE role_id = vai_tro_tai_xe;
    END;
    IF da_chan = 0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Không chặn xóa vai trò đang dùng'; END IF;
    ROLLBACK;
    SELECT 'ĐẠT: 6 kiểm tra ràng buộc phân hệ A' AS ket_qua;
END$$
DELIMITER ;
CALL kiem_thu_rang_buoc_phan_a();
DROP PROCEDURE kiem_thu_rang_buoc_phan_a;
