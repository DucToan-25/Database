-- ChargeFlow | Phân hệ A | MySQL 8.4 LTS / InnoDB
-- Chạy trong lược đồ trống đã được chọn. DATETIME được ghi theo UTC.
SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;
SET time_zone = '+00:00';

CREATE TABLE roles (
    role_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    code VARCHAR(50) NOT NULL,
    name VARCHAR(100) NOT NULL,
    description VARCHAR(255) NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (role_id),
    CONSTRAINT uq_roles_code UNIQUE (code),
    CONSTRAINT ck_roles_code CHECK (CHAR_LENGTH(TRIM(code)) > 0),
    CONSTRAINT ck_roles_name CHECK (CHAR_LENGTH(TRIM(name)) > 0),
    CONSTRAINT ck_roles_active CHECK (is_active IN (0, 1)),
    INDEX idx_roles_is_active (is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE users (
    user_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    role_id INT UNSIGNED NOT NULL,
    email VARCHAR(255) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    full_name VARCHAR(150) NOT NULL,
    phone_number VARCHAR(20) NULL,
    avatar_url VARCHAR(500) NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'PENDING_VERIFICATION',
    email_verified_at DATETIME NULL,
    last_login_at DATETIME NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    deleted_at DATETIME NULL,
    PRIMARY KEY (user_id),
    CONSTRAINT uq_users_email UNIQUE (email),
    CONSTRAINT uq_users_phone_number UNIQUE (phone_number),
    CONSTRAINT fk_users_roles FOREIGN KEY (role_id) REFERENCES roles (role_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_users_email CHECK (CHAR_LENGTH(TRIM(email)) > 0),
    CONSTRAINT ck_users_password CHECK (CHAR_LENGTH(password_hash) > 0),
    CONSTRAINT ck_users_name CHECK (CHAR_LENGTH(TRIM(full_name)) > 0),
    CONSTRAINT ck_users_phone CHECK (phone_number IS NULL OR CHAR_LENGTH(TRIM(phone_number)) > 0),
    CONSTRAINT ck_users_status CHECK (status IN ('PENDING_VERIFICATION', 'ACTIVE', 'INACTIVE', 'SUSPENDED')),
    INDEX idx_users_role_id (role_id),
    INDEX idx_users_status (status),
    INDEX idx_users_deleted_at (deleted_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE vehicles (
    vehicle_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id BIGINT UNSIGNED NOT NULL,
    brand VARCHAR(80) NOT NULL,
    model VARCHAR(100) NOT NULL,
    model_year SMALLINT UNSIGNED NULL,
    license_plate VARCHAR(20) NULL,
    vin VARCHAR(17) NULL,
    battery_capacity_kwh DECIMAL(6,2) NULL,
    max_ac_power_kw DECIMAL(6,2) NULL,
    max_dc_power_kw DECIMAL(6,2) NULL,
    is_default TINYINT(1) NOT NULL DEFAULT 0,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    -- Chỉ xe mặc định đang hoạt động và chưa xóa mới chiếm một khóa duy nhất.
    active_default_user_id BIGINT UNSIGNED GENERATED ALWAYS AS
        (CASE WHEN is_default = 1 AND is_active = 1 AND deleted_at IS NULL THEN user_id ELSE NULL END) VIRTUAL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    deleted_at DATETIME NULL,
    PRIMARY KEY (vehicle_id),
    CONSTRAINT uq_vehicles_license_plate UNIQUE (license_plate),
    CONSTRAINT uq_vehicles_vin UNIQUE (vin),
    CONSTRAINT uq_vehicles_active_default UNIQUE (active_default_user_id),
    CONSTRAINT fk_vehicles_users FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_vehicles_brand CHECK (CHAR_LENGTH(TRIM(brand)) > 0),
    CONSTRAINT ck_vehicles_model CHECK (CHAR_LENGTH(TRIM(model)) > 0),
    CONSTRAINT ck_vehicles_year CHECK (model_year IS NULL OR model_year BETWEEN 1990 AND 2100),
    CONSTRAINT ck_vehicles_plate CHECK (license_plate IS NULL OR CHAR_LENGTH(TRIM(license_plate)) > 0),
    CONSTRAINT ck_vehicles_vin CHECK (vin IS NULL OR CHAR_LENGTH(vin) = 17),
    CONSTRAINT ck_vehicles_battery CHECK (battery_capacity_kwh IS NULL OR battery_capacity_kwh > 0),
    CONSTRAINT ck_vehicles_ac_power CHECK (max_ac_power_kw IS NULL OR max_ac_power_kw > 0),
    CONSTRAINT ck_vehicles_dc_power CHECK (max_dc_power_kw IS NULL OR max_dc_power_kw > 0),
    CONSTRAINT ck_vehicles_default CHECK (is_default IN (0, 1)),
    CONSTRAINT ck_vehicles_active CHECK (is_active IN (0, 1)),
    INDEX idx_vehicles_user_active (user_id, is_active),
    INDEX idx_vehicles_user_default (user_id, is_default)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE connector_types (
    connector_type_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    code VARCHAR(40) NOT NULL,
    name VARCHAR(100) NOT NULL,
    current_type VARCHAR(10) NOT NULL,
    standard_name VARCHAR(100) NULL,
    max_power_kw DECIMAL(6,2) NULL,
    description VARCHAR(255) NULL,
    icon_url VARCHAR(500) NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (connector_type_id),
    CONSTRAINT uq_connector_types_code UNIQUE (code),
    CONSTRAINT ck_connector_types_code CHECK (CHAR_LENGTH(TRIM(code)) > 0),
    CONSTRAINT ck_connector_types_name CHECK (CHAR_LENGTH(TRIM(name)) > 0),
    CONSTRAINT ck_connector_types_current CHECK (current_type IN ('AC', 'DC', 'AC_DC')),
    CONSTRAINT ck_connector_types_power CHECK (max_power_kw IS NULL OR max_power_kw > 0),
    CONSTRAINT ck_connector_types_active CHECK (is_active IN (0, 1)),
    INDEX idx_connector_types_current_active (current_type, is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE vehicle_connector_compatibility (
    vehicle_id BIGINT UNSIGNED NOT NULL,
    connector_type_id INT UNSIGNED NOT NULL,
    is_primary TINYINT(1) NOT NULL DEFAULT 0,
    requires_adapter TINYINT(1) NOT NULL DEFAULT 0,
    max_supported_power_kw DECIMAL(6,2) NULL,
    notes VARCHAR(255) NULL,
    primary_vehicle_id BIGINT UNSIGNED GENERATED ALWAYS AS
        (CASE WHEN is_primary = 1 THEN vehicle_id ELSE NULL END) VIRTUAL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (vehicle_id, connector_type_id),
    CONSTRAINT uq_vcc_primary_vehicle UNIQUE (primary_vehicle_id),
    CONSTRAINT fk_vcc_vehicles FOREIGN KEY (vehicle_id) REFERENCES vehicles (vehicle_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_vcc_connector_types FOREIGN KEY (connector_type_id) REFERENCES connector_types (connector_type_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_vcc_primary CHECK (is_primary IN (0, 1)),
    CONSTRAINT ck_vcc_adapter CHECK (requires_adapter IN (0, 1)),
    CONSTRAINT ck_vcc_power CHECK (max_supported_power_kw IS NULL OR max_supported_power_kw > 0),
    INDEX idx_vcc_connector_vehicle (connector_type_id, vehicle_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
