-- ============================================================================
-- ChargeFlow - Module E: Du lieu mau (Seed Data) mo phong nhieu xe sac dong thoi
-- File: 02_module_e_seed_data.sql
-- He quan tri: MySQL 8.4 LTS (InnoDB)
-- Gia dinh: Da co it nhat 1 tram (station_id = 1, max_site_power_kw = 120.00)
--           va 3 phien sac (session_id = 1, 2, 3) thuoc tram 1 chong lan thoi gian.
-- ============================================================================

SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- Cau hinh dieu phoi cho tram 1:
-- site_limit_kw = 120.00 kW, du phong 10% -> cong suat kha dung = 108.00 kW
INSERT INTO smart_charging_profiles (
    profile_id, station_id, profile_name, strategy_code,
    site_limit_kw, safety_margin_percent, min_power_per_session_kw,
    interval_minutes, valid_from, valid_to, is_active
) VALUES
(
    1, 1, 'Cau hinh cao diem 15p', 'PRIORITY',
    120.00, 10.00, 7.00,
    15, '2026-12-01 00:00:00', NULL, 1
),
(
    2, 1, 'Cau hinh chia deu (du phong)', 'EQUAL_SHARE',
    120.00, 5.00, 7.00,
    15, '2026-11-01 00:00:00', '2026-11-30 23:59:59', 0
);

-- Kich ban mo phong khung gio cao diem 2026-12-18 18:00 - 18:15:
-- Tong nhu cau = 50 + 40 + 30 = 120 kW (vuot cong suat kha dung 108 kW)
-- Ket qua phan bo: S01 = 50 kW (FULL_POWER), S02 = 40 kW (FULL_POWER), S03 = 18 kW (SITE_LIMITED)
-- Tong allocated_kw = 108 kW <= 108 kW (HOP LE)
INSERT INTO power_allocations (
    session_id, profile_id, interval_start, interval_end,
    requested_kw, allocated_kw, priority_level, allocation_reason
) VALUES
(1, 1, '2026-12-18 18:00:00', '2026-12-18 18:15:00', 50.00, 50.00, 1, 'FULL_POWER'),
(2, 1, '2026-12-18 18:00:00', '2026-12-18 18:15:00', 40.00, 40.00, 2, 'FULL_POWER'),
(3, 1, '2026-12-18 18:00:00', '2026-12-18 18:15:00', 30.00, 18.00, 3, 'SITE_LIMITED'),

-- Khung ke tiep 2026-12-18 18:15 - 18:30:
-- Nhu cau giam con 45 + 35 + 20 = 100 kW <= 108 kW -> tat ca duoc cap du (FULL_POWER)
(1, 1, '2026-12-18 18:15:00', '2026-12-18 18:30:00', 45.00, 45.00, 1, 'FULL_POWER'),
(2, 1, '2026-12-18 18:15:00', '2026-12-18 18:30:00', 35.00, 35.00, 2, 'FULL_POWER'),
(3, 1, '2026-12-18 18:15:00', '2026-12-18 18:30:00', 20.00, 20.00, 3, 'FULL_POWER');
