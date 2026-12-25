-- ============================================================================
-- ChargeFlow - Module E: Truy van kiem tra nghiep vu & rang buoc
-- File: 03_module_e_test_queries.sql
-- He quan tri: MySQL 8.4 LTS (InnoDB)
-- Muc dich: Kiem tra tong cong suat, gioi han tram, chong lan khung thoi gian
--           va doi chieu trang thai phan bo (E01 - E10).
-- ============================================================================

-- [Q1] Tong hop cong suat yeu cau va thuc cap theo profile va khung thoi gian
-- So sanh voi cong suat kha dung = site_limit_kw * (1 - safety_margin_percent / 100)
SELECT
    p.station_id,
    p.profile_id,
    p.profile_name,
    a.interval_start,
    a.interval_end,
    COUNT(a.allocation_id) AS so_phien_sac,
    SUM(a.requested_kw) AS tong_requested_kw,
    SUM(a.allocated_kw) AS tong_allocated_kw,
    ROUND(p.site_limit_kw * (1 - p.safety_margin_percent / 100), 2) AS cong_suat_kha_dung_kw,
    CASE
        WHEN SUM(a.allocated_kw) > p.site_limit_kw * (1 - p.safety_margin_percent / 100)
            THEN 'VUOT_GIOI_HAN_KHA_DUNG'
        ELSE 'HOP_LE'
    END AS ket_luan
FROM power_allocations a
JOIN smart_charging_profiles p ON p.profile_id = a.profile_id
GROUP BY
    p.station_id, p.profile_id, p.profile_name,
    a.interval_start, a.interval_end,
    p.site_limit_kw, p.safety_margin_percent
ORDER BY p.station_id, a.interval_start;

-- [Q2] Phat hien cac khung thoi gian bi VUOT gioi han cong suat kha dung (ky vong: 0 dong)
SELECT
    p.station_id,
    p.profile_id,
    a.interval_start,
    a.interval_end,
    SUM(a.allocated_kw) AS tong_allocated_kw,
    ROUND(p.site_limit_kw * (1 - p.safety_margin_percent / 100), 2) AS cong_suat_kha_dung_kw
FROM power_allocations a
JOIN smart_charging_profiles p ON p.profile_id = a.profile_id
GROUP BY
    p.station_id, p.profile_id,
    a.interval_start, a.interval_end,
    p.site_limit_kw, p.safety_margin_percent
HAVING SUM(a.allocated_kw) > p.site_limit_kw * (1 - p.safety_margin_percent / 100);

-- [Q3] Kiem tra cau hinh site_limit_kw co vuot stations.max_site_power_kw khong (ky vong: 0 dong)
SELECT
    p.profile_id,
    p.station_id,
    p.profile_name,
    p.site_limit_kw,
    s.max_site_power_kw
FROM smart_charging_profiles p
JOIN stations s ON s.station_id = p.station_id
WHERE p.site_limit_kw > s.max_site_power_kw;

-- [Q4] Phat hien chong lan khung thoi gian cua cung mot phien sac (ky vong: 0 dong)
SELECT
    a1.session_id,
    a1.allocation_id AS alloc_1,
    a1.interval_start AS start_1,
    a1.interval_end AS end_1,
    a2.allocation_id AS alloc_2,
    a2.interval_start AS start_2,
    a2.interval_end AS end_2
FROM power_allocations a1
JOIN power_allocations a2
    ON a1.session_id = a2.session_id
   AND a1.allocation_id < a2.allocation_id
   AND a1.interval_start < a2.interval_end
   AND a1.interval_end > a2.interval_start;

-- [Q5] Kiem tra cac phien bi phan bo giam cong suat hoac phai cho (SITE_LIMITED / WAITING)
SELECT
    a.allocation_id,
    a.session_id,
    a.interval_start,
    a.interval_end,
    a.requested_kw,
    a.allocated_kw,
    (a.requested_kw - a.allocated_kw) AS kw_bi_cat_giam,
    a.allocation_reason
FROM power_allocations a
WHERE a.allocation_reason IN ('SITE_LIMITED', 'CONNECTOR_LIMITED', 'WAITING')
ORDER BY a.interval_start, a.priority_level;
