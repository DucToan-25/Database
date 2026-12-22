-- ============================================================================
-- DO AN CSDL: CHARGEFLOW - HE THONG QUAN LY TRAM SAC XE DIEN
-- MODULE B: HA TANG TRAM SAC & BAO TRI (5 BANG)
-- Nguoi thuc hien: TV2 - Vi Trung Kien
-- DBMS: MySQL 8.4 LTS (InnoDB)
-- ============================================================================

CREATE DATABASE IF NOT EXISTS chargeflow_tv2_test
CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

USE chargeflow_tv2_test;

-- Xoa bang cu theo thu tu bang con -> bang cha
DROP TRIGGER IF EXISTS trg_after_charge_point_status_update;
DROP TABLE IF EXISTS charge_point_status_logs;
DROP TABLE IF EXISTS maintenance_tickets;
DROP TABLE IF EXISTS charge_points;
DROP TABLE IF EXISTS chargers;
DROP TABLE IF EXISTS stations;

-- 2.1. Bang stations
CREATE TABLE stations (
    station_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    station_code VARCHAR(30) NOT NULL UNIQUE,
    station_name VARCHAR(150) NOT NULL,
    address VARCHAR(255) NOT NULL,
    latitude DECIMAL(10, 7) NOT NULL,
    longitude DECIMAL(10, 7) NOT NULL,
    max_site_power_kw DECIMAL(10, 2) NOT NULL,
    operating_status ENUM('ACTIVE', 'MAINTENANCE', 'INACTIVE', 'CLOSED')
        NOT NULL DEFAULT 'ACTIVE',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
        ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT chk_station_power CHECK (max_site_power_kw > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2.2. Bang chargers
CREATE TABLE chargers (
    charger_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    station_id BIGINT UNSIGNED NOT NULL,
    charger_code VARCHAR(50) NOT NULL UNIQUE,
    vendor VARCHAR(100) NULL,
    model VARCHAR(100) NULL,
    rated_power_kw DECIMAL(10, 2) NOT NULL,
    status ENUM('ONLINE', 'OFFLINE', 'MAINTENANCE', 'RETIRED')
        NOT NULL DEFAULT 'ONLINE',
    installed_at DATE NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_charger_power CHECK (rated_power_kw > 0),
    CONSTRAINT fk_chargers_station
        FOREIGN KEY (station_id) REFERENCES stations(station_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    INDEX idx_chargers_station_id (station_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2.3. Bang charge_points
CREATE TABLE charge_points (
    charge_point_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    charger_id BIGINT UNSIGNED NOT NULL,
    connector_type_id BIGINT UNSIGNED NOT NULL
        COMMENT 'FK -> connector_types(connector_type_id) cua TV1',
    connector_number TINYINT UNSIGNED NOT NULL,
    max_power_kw DECIMAL(10, 2) NOT NULL,
    status ENUM('AVAILABLE', 'RESERVED', 'CHARGING', 'FAULTED',
                'MAINTENANCE', 'UNAVAILABLE')
        NOT NULL DEFAULT 'AVAILABLE',
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
        ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT chk_charge_point_power CHECK (max_power_kw > 0),
    CONSTRAINT chk_connector_number CHECK (connector_number > 0),
    UNIQUE KEY uq_charger_connector_number (charger_id, connector_number),
    CONSTRAINT fk_charge_points_charger
        FOREIGN KEY (charger_id) REFERENCES chargers(charger_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
    -- Khi da co bang connector_types cua TV1, bo comment phan duoi:
    -- , CONSTRAINT fk_charge_points_connector_type
    --     FOREIGN KEY (connector_type_id)
    --     REFERENCES connector_types(connector_type_id)
    --     ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2.4. Bang maintenance_tickets
CREATE TABLE maintenance_tickets (
    ticket_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    charge_point_id BIGINT UNSIGNED NOT NULL,
    reported_by BIGINT UNSIGNED NOT NULL
        COMMENT 'FK -> users(user_id) cua TV1',
    assigned_to BIGINT UNSIGNED NULL
        COMMENT 'FK -> users(user_id) cua TV1',
    maintenance_type ENUM('CORRECTIVE', 'PREVENTIVE', 'INSPECTION') NOT NULL,
    priority ENUM('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')
        NOT NULL DEFAULT 'MEDIUM',
    issue_description TEXT NOT NULL,
    root_cause TEXT NULL,
    resolution_note TEXT NULL,
    status ENUM('OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED', 'CANCELLED')
        NOT NULL DEFAULT 'OPEN',
    downtime_start DATETIME NOT NULL,
    downtime_end DATETIME NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_downtime_range
        CHECK (downtime_end IS NULL OR downtime_end >= downtime_start),
    CONSTRAINT fk_tickets_charge_point
        FOREIGN KEY (charge_point_id)
        REFERENCES charge_points(charge_point_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
    -- Khi da co bang users cua TV1, bo comment hai FK duoi:
    -- , CONSTRAINT fk_tickets_reported_by
    --     FOREIGN KEY (reported_by) REFERENCES users(user_id)
    --     ON DELETE RESTRICT ON UPDATE CASCADE
    -- , CONSTRAINT fk_tickets_assigned_to
    --     FOREIGN KEY (assigned_to) REFERENCES users(user_id)
    --     ON DELETE SET NULL ON UPDATE CASCADE
    ,
    INDEX idx_tickets_charge_point (charge_point_id),
    INDEX idx_tickets_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2.5. Bang charge_point_status_logs
CREATE TABLE charge_point_status_logs (
    log_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    charge_point_id BIGINT UNSIGNED NOT NULL,
    old_status VARCHAR(30) NULL,
    new_status VARCHAR(30) NOT NULL,
    changed_by BIGINT UNSIGNED NULL
        COMMENT 'FK -> users(user_id) cua TV1; NULL neu tu dong',
    reason VARCHAR(255) NULL,
    changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_status_logs_charge_point
        FOREIGN KEY (charge_point_id)
        REFERENCES charge_points(charge_point_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
    -- Khi da co bang users cua TV1, bo comment FK duoi:
    -- , CONSTRAINT fk_status_logs_changed_by
    --     FOREIGN KEY (changed_by) REFERENCES users(user_id)
    --     ON DELETE SET NULL ON UPDATE CASCADE
    ,
    INDEX idx_status_logs_charge_point_time (charge_point_id, changed_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. TRIGGER TU DONG GHI NHAT KY KHI TRANG THAI THAY DOI
DELIMITER $$

CREATE TRIGGER trg_after_charge_point_status_update
AFTER UPDATE ON charge_points
FOR EACH ROW
BEGIN
    IF NOT (OLD.status <=> NEW.status) THEN
        INSERT INTO charge_point_status_logs
            (charge_point_id, old_status, new_status, changed_by, reason)
        VALUES
            (NEW.charge_point_id, OLD.status, NEW.status, NULL,
             'Cap nhat trang thai tu dong qua Trigger');
    END IF;
END$$

DELIMITER ;

-- 4. DU LIEU MAU
INSERT INTO stations
    (station_code, station_name, address, latitude, longitude,
     max_site_power_kw, operating_status)
VALUES
    ('STN-HN-01', 'ChargeFlow Tay Son',
     '175 Tay Son, Dong Da, Ha Noi', 21.0073820, 105.8247090, 300.00, 'ACTIVE'),
    ('STN-HN-02', 'ChargeFlow Cau Giay',
     '100 Cau Giay, Ha Noi', 21.0333330, 105.8000000, 180.00, 'ACTIVE'),
    ('STN-HN-03', 'ChargeFlow Giai Phong',
     '200 Giai Phong, Hoang Mai, Ha Noi', 20.9951200, 105.8415200, 240.00, 'MAINTENANCE');

INSERT INTO chargers
    (station_id, charger_code, vendor, model, rated_power_kw, status, installed_at)
VALUES
    (1, 'CHG-TS-001', 'ABB', 'Terra 124', 120.00, 'ONLINE', '2026-01-15'),
    (1, 'CHG-TS-002', 'ABB', 'Terra 184', 180.00, 'ONLINE', '2026-02-20'),
    (2, 'CHG-CG-001', 'Delta', 'DC Wallbox', 60.00, 'ONLINE', '2026-03-10'),
    (2, 'CHG-CG-002', 'ABB', 'Terra 124', 120.00, 'MAINTENANCE', '2026-03-15'),
    (3, 'CHG-GP-001', 'Siemens', 'Sicharge D', 240.00, 'OFFLINE', '2026-04-01');

-- connector_type_id: 1 = CCS2, 2 = Type 2 (gia lap theo Module A)
INSERT INTO charge_points
    (charger_id, connector_type_id, connector_number, max_power_kw, status)
VALUES
    (1, 1, 1, 60.00, 'AVAILABLE'),
    (1, 2, 2, 60.00, 'CHARGING'),
    (2, 1, 1, 180.00, 'AVAILABLE'),
    (3, 1, 1, 60.00, 'RESERVED'),
    (4, 1, 1, 60.00, 'MAINTENANCE'),
    (5, 1, 1, 240.00, 'FAULTED');

INSERT INTO maintenance_tickets
    (charge_point_id, reported_by, assigned_to, maintenance_type, priority,
     issue_description, root_cause, resolution_note, status,
     downtime_start, downtime_end)
VALUES
    (5, 2, 3, 'PREVENTIVE', 'MEDIUM',
     'Bao tri dinh ky dau sac so 1 tai Cau Giay',
     'Kiem tra ve sinh tiep diem', NULL, 'IN_PROGRESS',
     '2026-12-20 08:00:00', NULL),
    (6, 2, 3, 'CORRECTIVE', 'HIGH',
     'Dau sac bao loi qua nhiet khi nap DC tai tram Giai Phong',
     NULL, NULL, 'OPEN', '2026-12-21 14:30:00', NULL);

-- Test trigger: chuyen charge_point_id = 1 tu AVAILABLE sang RESERVED
UPDATE charge_points
SET status = 'RESERVED'
WHERE charge_point_id = 1;

-- 5. TRUY VAN KIEM CHUNG
-- 5.1. Kiem tra cau truc Tram -> Tru -> Dau sac
SELECT
    s.station_code,
    s.station_name,
    c.charger_code,
    cp.charge_point_id,
    cp.connector_number,
    cp.max_power_kw,
    cp.status AS charge_point_status
FROM stations s
JOIN chargers c ON s.station_id = c.station_id
JOIN charge_points cp ON c.charger_id = cp.charger_id
ORDER BY s.station_id, c.charger_id, cp.connector_number;

-- 5.2. Kiem tra trigger da ghi nhat ky
SELECT * FROM charge_point_status_logs
ORDER BY changed_at, log_id;

-- 5.3. Danh sach phieu bao tri dang mo/dang xu ly
SELECT
    ticket_id, charge_point_id, maintenance_type,
    priority, status, downtime_start
FROM maintenance_tickets
WHERE status IN ('OPEN', 'IN_PROGRESS');
