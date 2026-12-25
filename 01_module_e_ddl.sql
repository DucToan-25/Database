-- ============================================================================
-- ChargeFlow - Module E: Dieu phoi cong suat & Kiem thu (Thanh vien 5)
-- File: 01_module_e_ddl.sql
-- He quan tri: MySQL 8.4 LTS (InnoDB)
-- Muc dich: Tao 2 bang smart_charging_profiles va power_allocations
-- Luu y: Chay sau khi da co bang stations (Module B) va charging_sessions (Module C)
-- ============================================================================

SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- 1. Bang smart_charging_profiles
-- Luu cau hinh dieu phoi cong suat theo tung tram.
-- Tai mot thoi diem, moi tram chi co toi da 1 profile dang hoat dong (is_active = 1).
CREATE TABLE IF NOT EXISTS smart_charging_profiles (
    profile_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    station_id BIGINT UNSIGNED NOT NULL,
    profile_name VARCHAR(100) NOT NULL,
    strategy_code VARCHAR(20) NOT NULL,
    site_limit_kw DECIMAL(8,2) NOT NULL,
    safety_margin_percent DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    min_power_per_session_kw DECIMAL(6,2) NULL,
    interval_minutes SMALLINT UNSIGNED NOT NULL DEFAULT 15,
    valid_from DATETIME NOT NULL,
    valid_to DATETIME NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    -- Cot sinh tu dong de ep rang buoc toi da 1 profile active moi tram tren MySQL 8.4
    active_station_key BIGINT UNSIGNED
        GENERATED ALWAYS AS (IF(is_active = 1, station_id, NULL)) STORED,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_smart_charging_profiles PRIMARY KEY (profile_id),
    CONSTRAINT fk_scp_station FOREIGN KEY (station_id)
        REFERENCES stations(station_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT uq_scp_station_name UNIQUE (station_id, profile_name),
    CONSTRAINT uq_scp_active_station UNIQUE (active_station_key),

    CONSTRAINT chk_scp_strategy CHECK (strategy_code IN ('EQUAL_SHARE', 'PRIORITY', 'DEPARTURE_TIME')),
    CONSTRAINT chk_scp_site_limit CHECK (site_limit_kw > 0),
    CONSTRAINT chk_scp_safety_margin CHECK (safety_margin_percent BETWEEN 0.00 AND 100.00),
    CONSTRAINT chk_scp_min_power CHECK (min_power_per_session_kw IS NULL OR min_power_per_session_kw >= 0),
    CONSTRAINT chk_scp_interval CHECK (interval_minutes IN (5, 15, 30, 60)),
    CONSTRAINT chk_scp_valid_range CHECK (valid_to IS NULL OR valid_to > valid_from),
    CONSTRAINT chk_scp_is_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. Bang power_allocations
-- Luu cong suat yeu cau va cong suat thuc cap cho tung phien sac trong tung khung thoi gian.
CREATE TABLE IF NOT EXISTS power_allocations (
    allocation_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    session_id BIGINT UNSIGNED NOT NULL,
    profile_id BIGINT UNSIGNED NOT NULL,
    interval_start DATETIME NOT NULL,
    interval_end DATETIME NOT NULL,
    requested_kw DECIMAL(8,2) NOT NULL,
    allocated_kw DECIMAL(8,2) NOT NULL,
    priority_level TINYINT UNSIGNED NULL,
    allocation_reason VARCHAR(30) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_power_allocations PRIMARY KEY (allocation_id),
    CONSTRAINT fk_pa_session FOREIGN KEY (session_id)
        REFERENCES charging_sessions(session_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_pa_profile FOREIGN KEY (profile_id)
        REFERENCES smart_charging_profiles(profile_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    CONSTRAINT uq_pa_session_interval_start UNIQUE (session_id, interval_start),

    CONSTRAINT chk_pa_interval_range CHECK (interval_end > interval_start),
    CONSTRAINT chk_pa_requested_kw CHECK (requested_kw >= 0),
    CONSTRAINT chk_pa_allocated_kw CHECK (allocated_kw >= 0 AND allocated_kw <= requested_kw),
    CONSTRAINT chk_pa_reason CHECK (
        allocation_reason IN ('FULL_POWER', 'SITE_LIMITED', 'CONNECTOR_LIMITED', 'WAITING')
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Index ho tro truy van kiem tra gioi han cong suat theo khung thoi gian va profile
CREATE INDEX idx_pa_profile_interval ON power_allocations (profile_id, interval_start, interval_end);
CREATE INDEX idx_pa_session_time ON power_allocations (session_id, interval_start, interval_end);
