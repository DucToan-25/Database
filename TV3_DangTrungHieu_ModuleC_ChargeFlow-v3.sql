-- Module C: Dat cho va Phien sac (ChargeFlow)
-- Thanh vien 3: Dang Trung Hieu - Lop 67CNTT1

-- =====================================
-- 1. TAO BANG
-- =====================================

CREATE TABLE dat_cho (
    ma_dat_cho INT PRIMARY KEY AUTO_INCREMENT,
    ma_hien_thi_dat_cho VARCHAR(32) NOT NULL UNIQUE,
    ma_nguoi_dung INT NOT NULL,
    ma_phuong_tien INT NOT NULL,
    ma_dau_sac INT NOT NULL,
    thoi_gian_bat_dau DATETIME NOT NULL,
    thoi_gian_ket_thuc DATETIME NOT NULL,
    trang_thai VARCHAR(30) DEFAULT 'CHO_XAC_NHAN',
    ly_do_huy VARCHAR(255),
    FOREIGN KEY (ma_nguoi_dung) REFERENCES nguoi_dung(ma_nguoi_dung),
    FOREIGN KEY (ma_phuong_tien) REFERENCES phuong_tien(ma_phuong_tien),
    FOREIGN KEY (ma_dau_sac) REFERENCES dau_sac(ma_dau_sac)
);

CREATE TABLE lich_su_trang_thai_dat_cho (
    ma_lich_su INT PRIMARY KEY AUTO_INCREMENT,
    ma_dat_cho INT NOT NULL,
    trang_thai_cu VARCHAR(30),
    trang_thai_moi VARCHAR(30) NOT NULL,
    nguoi_thay_doi INT,
    ly_do VARCHAR(255),
    thoi_gian_thay_doi DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (ma_dat_cho) REFERENCES dat_cho(ma_dat_cho),
    FOREIGN KEY (nguoi_thay_doi) REFERENCES nguoi_dung(ma_nguoi_dung)
);

CREATE TABLE phien_sac (
    ma_phien_sac INT PRIMARY KEY AUTO_INCREMENT,
    ma_hien_thi_phien VARCHAR(32) NOT NULL UNIQUE,
    ma_dat_cho INT UNIQUE,
    ma_nguoi_dung INT NOT NULL,
    ma_phuong_tien INT NOT NULL,
    ma_dau_sac INT NOT NULL,
    thoi_gian_bat_dau DATETIME NOT NULL,
    thoi_gian_ket_thuc DATETIME,
    chi_so_dau_wh INT DEFAULT 0,
    chi_so_cuoi_wh INT,
    dien_nang_kwh DECIMAL(10,3) DEFAULT 0,
    trang_thai VARCHAR(30) DEFAULT 'CHUAN_BI',
    ly_do_dung VARCHAR(100),
    FOREIGN KEY (ma_dat_cho) REFERENCES dat_cho(ma_dat_cho),
    FOREIGN KEY (ma_nguoi_dung) REFERENCES nguoi_dung(ma_nguoi_dung),
    FOREIGN KEY (ma_phuong_tien) REFERENCES phuong_tien(ma_phuong_tien),
    FOREIGN KEY (ma_dau_sac) REFERENCES dau_sac(ma_dau_sac)
);

CREATE TABLE chi_so_cong_to (
    ma_chi_so INT PRIMARY KEY AUTO_INCREMENT,
    ma_phien_sac INT NOT NULL,
    thoi_diem_do DATETIME NOT NULL,
    dien_nang_tich_luy_wh INT NOT NULL,
    cong_suat_kw DECIMAL(6,2) NOT NULL,
    dien_ap_v DECIMAL(6,2),
    dong_dien_a DECIMAL(6,2),
    phan_tram_pin INT,
    FOREIGN KEY (ma_phien_sac) REFERENCES phien_sac(ma_phien_sac)
);

-- =====================================
-- 2. DU LIEU MAU
-- =====================================

INSERT INTO dat_cho (ma_hien_thi_dat_cho, ma_nguoi_dung, ma_phuong_tien, ma_dau_sac, thoi_gian_bat_dau, thoi_gian_ket_thuc, trang_thai, ly_do_huy)
VALUES
('DC-001', 1, 1, 1, '2026-12-24 08:00:00', '2026-12-24 09:30:00', 'HOAN_THANH', NULL),
('DC-002', 2, 2, 2, '2026-12-24 10:00:00', '2026-12-24 11:30:00', 'DA_NHAN_CHO', NULL),
('DC-003', 3, 3, 1, '2026-12-24 13:00:00', '2026-12-24 14:30:00', 'DA_XAC_NHAN', NULL),
('DC-004', 1, 1, 1, '2026-12-24 14:00:00', '2026-12-24 15:00:00', 'CHO_XAC_NHAN', NULL),
('DC-005', 2, 2, 3, '2026-12-24 16:00:00', '2026-12-24 17:00:00', 'DA_HUY', 'Doi lich');

INSERT INTO lich_su_trang_thai_dat_cho (ma_dat_cho, trang_thai_cu, trang_thai_moi, nguoi_thay_doi, ly_do)
VALUES
(1, NULL, 'CHO_XAC_NHAN', 1, 'Tao dat cho'),
(1, 'CHO_XAC_NHAN', 'DA_XAC_NHAN', NULL, 'Tu dong xac nhan'),
(1, 'DA_XAC_NHAN', 'DA_NHAN_CHO', 1, 'Da nhan cho'),
(1, 'DA_NHAN_CHO', 'HOAN_THANH', NULL, 'Sac xong'),
(5, 'CHO_XAC_NHAN', 'DA_HUY', 2, 'Doi lich');

INSERT INTO phien_sac (ma_hien_thi_phien, ma_dat_cho, ma_nguoi_dung, ma_phuong_tien, ma_dau_sac, thoi_gian_bat_dau, thoi_gian_ket_thuc, chi_so_dau_wh, chi_so_cuoi_wh, dien_nang_kwh, trang_thai, ly_do_dung)
VALUES
('PS-001', 1, 1, 1, 1, '2026-12-24 08:02:00', '2026-12-24 09:20:00', 100000, 145000, 45.0, 'HOAN_THANH', 'SAC_DAY'),
('PS-002', 2, 2, 2, 2, '2026-12-24 10:05:00', NULL, 50000, NULL, 18.5, 'DANG_SAC', NULL),
('PS-003', NULL, 3, 3, 3, '2026-12-24 09:00:00', '2026-12-24 09:50:00', 20000, 52000, 32.0, 'HOAN_THANH', 'NGUOI_DUNG_DUNG'),
('PS-004', NULL, 1, 1, 2, '2026-12-24 11:40:00', '2026-12-24 11:55:00', 80000, 84000, 4.0, 'LOI', 'LOI');

INSERT INTO chi_so_cong_to (ma_phien_sac, thoi_diem_do, dien_nang_tich_luy_wh, cong_suat_kw, dien_ap_v, dong_dien_a, phan_tram_pin)
VALUES
(1, '2026-12-24 08:15:00', 110000, 48.5, 400, 121.2, 45),
(1, '2026-12-24 08:45:00', 130000, 52.0, 398, 130.5, 75),
(1, '2026-12-24 09:15:00', 144000, 18.0, 402, 44.8, 98),
(2, '2026-12-24 10:15:00', 58000, 42.0, 395, 106.3, 52),
(4, '2026-12-24 11:50:00', 83500, 12.0, 365, 32.9, 60);

-- =====================================
-- 3. TRUY VAN KIEM THU
-- =====================================

-- Cau 1: Liet ke cac luot dat cho dang 'DA_XAC_NHAN'
SELECT ma_hien_thi_dat_cho, ma_dau_sac, thoi_gian_bat_dau, thoi_gian_ket_thuc
FROM dat_cho
WHERE trang_thai = 'DA_XAC_NHAN';

-- Cau 2: Tim cac cap dat cho trung khung gio tren cung mot dau sac
SELECT d1.ma_hien_thi_dat_cho, d2.ma_hien_thi_dat_cho, d1.ma_dau_sac
FROM dat_cho d1, dat_cho d2
WHERE d1.ma_dau_sac = d2.ma_dau_sac
  AND d1.ma_dat_cho < d2.ma_dat_cho
  AND d1.thoi_gian_bat_dau < d2.thoi_gian_ket_thuc
  AND d1.thoi_gian_ket_thuc > d2.thoi_gian_bat_dau
  AND d1.trang_thai IN ('CHO_XAC_NHAN', 'DA_XAC_NHAN', 'DA_NHAN_CHO')
  AND d2.trang_thai IN ('CHO_XAC_NHAN', 'DA_XAC_NHAN', 'DA_NHAN_CHO');

-- Cau 3: Liet ke cac phien sac vang lai (khong dat cho truoc)
SELECT ma_hien_thi_phien, ma_nguoi_dung, ma_dau_sac, dien_nang_kwh, trang_thai
FROM phien_sac
WHERE ma_dat_cho IS NULL;

-- Cau 4: Tim cac ban ghi do co dien ap ngoai nguong 380V - 420V
SELECT ma_phien_sac, thoi_diem_do, dien_ap_v, dong_dien_a
FROM chi_so_cong_to
WHERE dien_ap_v < 380 OR dien_ap_v > 420;

-- Cau 5: Hien thi ho ten nguoi dung, bien so xe va ma dat cho dang hoat dong
SELECT ho_ten, bien_so_xe, ma_hien_thi_dat_cho, trang_thai
FROM dat_cho, nguoi_dung, phuong_tien
WHERE dat_cho.ma_nguoi_dung = nguoi_dung.ma_nguoi_dung
  AND dat_cho.ma_phuong_tien = phuong_tien.ma_phuong_tien
  AND trang_thai IN ('CHO_XAC_NHAN', 'DA_XAC_NHAN', 'DA_NHAN_CHO');

-- Cau 6: Tinh tong dien nang (kWh) theo tung dau sac cua cac phien da 'HOAN_THANH'
SELECT ma_dau_sac, SUM(dien_nang_kwh) AS tong_kwh
FROM phien_sac
WHERE trang_thai = 'HOAN_THANH'
GROUP BY ma_dau_sac;
