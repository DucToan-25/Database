# SCRIPT SQL & KIỂM THỬ — MODULE D: BIỂU GIÁ VÀ THANH TOÁN

**Dự án:** ChargeFlow\
**Người phụ trách:** TV4 · Lê Quang Huy\
**Hệ quản trị CSDL:** MySQL 8.4 LTS (InnoDB)\
**Lưu ý tích hợp:** Đã thống nhất kiểu dữ liệu `connector_type_id` là `INT UNSIGNED` để khớp 100% với PK bảng `connector_types` (Module A - TV1).

---

## 1. Tạo bảng (DDL) & Ràng buộc toàn vẹn

```sql
-- Bảng 1: tariffs (Biểu giá sạc)
CREATE TABLE IF NOT EXISTS tariffs (
    tariff_id           BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tariff_code         VARCHAR(30)     NOT NULL,
    tariff_name         VARCHAR(100)    NOT NULL,
    station_id          BIGINT UNSIGNED NULL COMMENT 'FK -> stations(station_id), NULL = dùng chung toàn hệ thống',
    connector_type_id   INT UNSIGNED    NULL COMMENT 'FK -> connector_types(connector_type_id) [Đồng bộ kiểu với TV1]',
    currency            CHAR(3)         NOT NULL DEFAULT 'VND',
    is_active           BOOLEAN         NOT NULL DEFAULT TRUE,
    created_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT uq_tariffs_code UNIQUE (tariff_code),
    CONSTRAINT fk_tariffs_station
        FOREIGN KEY (station_id) REFERENCES stations(station_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_tariffs_connector_type
        FOREIGN KEY (connector_type_id) REFERENCES connector_types(connector_type_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_tariffs_lookup ON tariffs (station_id, connector_type_id, is_active);

-- Bảng 2: tariff_periods (Khung giờ và đơn giá chi tiết)
CREATE TABLE IF NOT EXISTS tariff_periods (
    tariff_period_id    BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tariff_id           BIGINT UNSIGNED NOT NULL,
    period_name         VARCHAR(50)     NOT NULL COMMENT 'VD: OFF_PEAK, NORMAL, PEAK',
    start_time          TIME            NOT NULL,
    end_time            TIME            NOT NULL,
    price_per_kwh       DECIMAL(12,2)   NOT NULL,
    idle_fee_per_min    DECIMAL(10,2)   NOT NULL DEFAULT 0.00,
    valid_from          DATETIME        NOT NULL,
    valid_to            DATETIME        NULL COMMENT 'NULL = còn hiệu lực vô thời hạn',

    CONSTRAINT fk_tariff_periods_tariff
        FOREIGN KEY (tariff_id) REFERENCES tariffs(tariff_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT chk_tp_time_range CHECK (end_time > start_time),
    CONSTRAINT chk_tp_price CHECK (price_per_kwh >= 0),
    CONSTRAINT chk_tp_idle_fee CHECK (idle_fee_per_min >= 0),
    CONSTRAINT chk_tp_valid_range CHECK (valid_to IS NULL OR valid_to > valid_from)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_tariff_period_lookup
    ON tariff_periods (tariff_id, valid_from, valid_to, start_time, end_time);

-- Bảng 3: invoices (Hóa đơn sạc điện - Snapshot giá bất biến)
CREATE TABLE IF NOT EXISTS invoices (
    invoice_id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    invoice_number          VARCHAR(30)     NOT NULL,
    session_id              BIGINT UNSIGNED NOT NULL,
    user_id                 BIGINT UNSIGNED NOT NULL COMMENT 'Chủ hóa đơn (khớp charging_sessions.user_id)',
    applied_tariff_id       BIGINT UNSIGNED NOT NULL,
    total_kwh               DECIMAL(10,3)   NOT NULL,
    applied_unit_price_avg  DECIMAL(12,2)   NOT NULL,
    pricing_breakdown_json  JSON            NOT NULL COMMENT 'Chi tiết từng lát cắt khung giờ đã tính tiền',
    energy_amount           DECIMAL(14,2)   NOT NULL,
    idle_fee_amount         DECIMAL(14,2)   NOT NULL DEFAULT 0.00,
    tax_rate                DECIMAL(5,2)    NOT NULL DEFAULT 8.00,
    tax_amount              DECIMAL(14,2)   NOT NULL,
    total_amount            DECIMAL(14,2)   NOT NULL,
    status                  ENUM('UNPAID','PARTIALLY_PAID','PAID','CANCELLED','REFUNDED')
                                            NOT NULL DEFAULT 'UNPAID',
    issued_at               DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    paid_at                 DATETIME        NULL,

    CONSTRAINT uq_invoices_number UNIQUE (invoice_number),
    CONSTRAINT uq_invoices_session UNIQUE (session_id),
    CONSTRAINT fk_invoices_session
        FOREIGN KEY (session_id) REFERENCES charging_sessions(session_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_invoices_user
        FOREIGN KEY (user_id) REFERENCES users(user_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_invoices_tariff
        FOREIGN KEY (applied_tariff_id) REFERENCES tariffs(tariff_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT chk_inv_kwh CHECK (total_kwh >= 0),
    CONSTRAINT chk_inv_unit_price CHECK (applied_unit_price_avg >= 0),
    CONSTRAINT chk_inv_energy_amt CHECK (energy_amount >= 0),
    CONSTRAINT chk_inv_idle_amt CHECK (idle_fee_amount >= 0),
    CONSTRAINT chk_inv_tax_rate CHECK (tax_rate >= 0),
    CONSTRAINT chk_inv_tax_amt CHECK (tax_amount >= 0),
    CONSTRAINT chk_inv_total_amt CHECK (total_amount >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Bảng 4: payments (Giao dịch thanh toán & hoàn tiền, hỗ trợ Idempotency)
CREATE TABLE IF NOT EXISTS payments (
    payment_id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    payment_code            VARCHAR(40)     NOT NULL,
    invoice_id              BIGINT UNSIGNED NOT NULL,
    payer_user_id           BIGINT UNSIGNED NOT NULL COMMENT 'Người thực hiện thanh toán',
    payment_type            ENUM('CHARGE','REFUND') NOT NULL DEFAULT 'CHARGE',
    refund_of_payment_id    BIGINT UNSIGNED NULL COMMENT 'Tự tham chiếu payment_id gốc khi hoàn tiền',
    amount                  DECIMAL(14,2)   NOT NULL,
    payment_method          ENUM('WALLET','BANK_TRANSFER','CREDIT_CARD','QR_CODE','CASH') NOT NULL,
    transaction_ref         VARCHAR(100)    NULL COMMENT 'Khóa Idempotency từ cổng thanh toán/ngân hàng',
    status                  ENUM('PENDING','SUCCESS','FAILED') NOT NULL DEFAULT 'PENDING',
    paid_at                 DATETIME        NULL,
    created_at              DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_payments_code UNIQUE (payment_code),
    CONSTRAINT uq_payments_tx_ref UNIQUE (transaction_ref),
    CONSTRAINT fk_payments_invoice
        FOREIGN KEY (invoice_id) REFERENCES invoices(invoice_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_payments_payer
        FOREIGN KEY (payer_user_id) REFERENCES users(user_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_payments_refund_of
        FOREIGN KEY (refund_of_payment_id) REFERENCES payments(payment_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT chk_pay_amount CHECK (amount > 0),
    CONSTRAINT chk_pay_type_refund_ref CHECK (
        (payment_type = 'CHARGE' AND refund_of_payment_id IS NULL)
        OR (payment_type = 'REFUND' AND refund_of_payment_id IS NOT NULL)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_payments_invoice_status ON payments (invoice_id, payment_type, status);
```

---

## 2. Trigger bảo vệ toàn vẹn dữ liệu

```sql
DELIMITER $$

-- 2.1. Chặn chồng lấn khung giờ trên cùng một biểu giá
CREATE TRIGGER trg_tp_bi_no_overlap
BEFORE INSERT ON tariff_periods
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1 FROM tariff_periods tp
        WHERE tp.tariff_id = NEW.tariff_id
          AND (tp.valid_to IS NULL OR tp.valid_to > NEW.valid_from)
          AND (NEW.valid_to IS NULL OR tp.valid_from < NEW.valid_to)
          AND tp.start_time < NEW.end_time
          AND tp.end_time > NEW.start_time
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Khung giờ biểu giá bị chồng lấn với một khung giờ khác đang có hiệu lực.';
    END IF;
END$$

-- 2.2. Bảo đảm chủ hóa đơn khớp với người sạc trong phiên sạc
CREATE TRIGGER trg_invoices_bi_match_user
BEFORE INSERT ON invoices
FOR EACH ROW
BEGIN
    DECLARE v_session_user_id BIGINT UNSIGNED;
    SELECT user_id INTO v_session_user_id
    FROM charging_sessions
    WHERE session_id = NEW.session_id;

    IF v_session_user_id IS NOT NULL AND v_session_user_id <> NEW.user_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'invoices.user_id phải khớp với charging_sessions.user_id.';
    END IF;
END$$

-- 2.3. Khóa bất biến các cột tài chính trên hóa đơn sau khi phát hành
CREATE TRIGGER trg_invoices_bu_immutable_snapshot
BEFORE UPDATE ON invoices
FOR EACH ROW
BEGIN
    IF OLD.total_kwh <> NEW.total_kwh
       OR OLD.applied_tariff_id <> NEW.applied_tariff_id
       OR OLD.applied_unit_price_avg <> NEW.applied_unit_price_avg
       OR OLD.energy_amount <> NEW.energy_amount
       OR OLD.idle_fee_amount <> NEW.idle_fee_amount
       OR OLD.tax_rate <> NEW.tax_rate
       OR OLD.tax_amount <> NEW.tax_amount
       OR OLD.total_amount <> NEW.total_amount THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Không được phép chỉnh sửa số tiền/đơn giá lịch sử trên hóa đơn đã phát hành.';
    END IF;
END$$

DELIMITER ;
```

---

## 3. Stored Procedure: Thanh toán một phần, Hoàn tiền & Idempotency

```sql
DELIMITER $$

CREATE PROCEDURE sp_record_payment (
    IN  p_payment_code          VARCHAR(40),
    IN  p_invoice_id            BIGINT UNSIGNED,
    IN  p_payer_user_id         BIGINT UNSIGNED,
    IN  p_payment_type          ENUM('CHARGE','REFUND'),
    IN  p_refund_of_payment_id  BIGINT UNSIGNED,
    IN  p_amount                DECIMAL(14,2),
    IN  p_payment_method        ENUM('WALLET','BANK_TRANSFER','CREDIT_CARD','QR_CODE','CASH'),
    IN  p_transaction_ref       VARCHAR(100),
    OUT p_result_message        VARCHAR(255)
)
BEGIN
    DECLARE v_total_amount      DECIMAL(14,2);
    DECLARE v_inv_status        VARCHAR(20);
    DECLARE v_net_paid          DECIMAL(14,2);
    DECLARE v_existing_id       BIGINT UNSIGNED;
    DECLARE v_orig_charge_amt   DECIMAL(14,2);
    DECLARE v_already_refunded  DECIMAL(14,2);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Kiểm tra IDEMPOTENCY (chống gửi lặp cùng transaction_ref)
    IF p_transaction_ref IS NOT NULL THEN
        SELECT payment_id INTO v_existing_id
        FROM payments
        WHERE transaction_ref = p_transaction_ref
        LIMIT 1;

        IF v_existing_id IS NOT NULL THEN
            SET p_result_message = CONCAT('IDEMPOTENT_OK: Giao dịch đã được ghi nhận trước đó (payment_id=', v_existing_id, ').');
            LEAVE sp_record_payment;
        END IF;
    END IF;

    START TRANSACTION;

    -- Khóa mức dòng hóa đơn cha để tuần tự hóa các giao dịch đồng thời
    SELECT total_amount, status
      INTO v_total_amount, v_inv_status
    FROM invoices
    WHERE invoice_id = p_invoice_id
    FOR UPDATE;

    IF v_total_amount IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Không tìm thấy hóa đơn.';
    END IF;

    SELECT COALESCE(SUM(CASE
        WHEN payment_type = 'CHARGE' AND status = 'SUCCESS' THEN amount
        WHEN payment_type = 'REFUND' AND status = 'SUCCESS' THEN -amount
        ELSE 0 END), 0.00)
      INTO v_net_paid
    FROM payments
    WHERE invoice_id = p_invoice_id;

    IF p_payment_type = 'CHARGE' THEN
        IF v_inv_status NOT IN ('UNPAID', 'PARTIALLY_PAID') THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Hóa đơn không ở trạng thái cho phép thu thêm tiền.';
        END IF;

        IF (v_net_paid + p_amount) > v_total_amount THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tổng tiền thanh toán vượt quá tổng giá trị hóa đơn.';
        END IF;

        INSERT INTO payments (
            payment_code, invoice_id, payer_user_id, payment_type,
            refund_of_payment_id, amount, payment_method, transaction_ref, status, paid_at
        ) VALUES (
            p_payment_code, p_invoice_id, p_payer_user_id, 'CHARGE',
            NULL, p_amount, p_payment_method, p_transaction_ref, 'SUCCESS', NOW()
        );

        SET v_net_paid = v_net_paid + p_amount;

        IF v_net_paid = v_total_amount THEN
            UPDATE invoices SET status = 'PAID', paid_at = NOW() WHERE invoice_id = p_invoice_id;
            SET p_result_message = 'SUCCESS: Hóa đơn đã được thanh toán đủ (PAID).';
        ELSE
            UPDATE invoices SET status = 'PARTIALLY_PAID' WHERE invoice_id = p_invoice_id;
            SET p_result_message = 'SUCCESS: Đã ghi nhận thanh toán một phần (PARTIALLY_PAID).';
        END IF;

    ELSE -- p_payment_type = 'REFUND'
        SELECT amount INTO v_orig_charge_amt
        FROM payments
        WHERE payment_id = p_refund_of_payment_id
          AND invoice_id = p_invoice_id
          AND payment_type = 'CHARGE'
          AND status = 'SUCCESS'
        FOR UPDATE;

        IF v_orig_charge_amt IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Giao dịch gốc để hoàn tiền không hợp lệ.';
        END IF;

        SELECT COALESCE(SUM(amount), 0.00) INTO v_already_refunded
        FROM payments
        WHERE refund_of_payment_id = p_refund_of_payment_id
          AND payment_type = 'REFUND'
          AND status = 'SUCCESS';

        IF (v_already_refunded + p_amount) > v_orig_charge_amt THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Số tiền hoàn vượt quá giá trị giao dịch gốc.';
        END IF;

        INSERT INTO payments (
            payment_code, invoice_id, payer_user_id, payment_type,
            refund_of_payment_id, amount, payment_method, transaction_ref, status, paid_at
        ) VALUES (
            p_payment_code, p_invoice_id, p_payer_user_id, 'REFUND',
            p_refund_of_payment_id, p_amount, p_payment_method, p_transaction_ref, 'SUCCESS', NOW()
        );

        SET v_net_paid = v_net_paid - p_amount;

        IF v_net_paid = 0 THEN
            UPDATE invoices SET status = 'REFUNDED' WHERE invoice_id = p_invoice_id;
            SET p_result_message = 'SUCCESS: Đã hoàn trả toàn bộ hóa đơn (REFUNDED).';
        ELSE
            UPDATE invoices SET status = 'PARTIALLY_PAID' WHERE invoice_id = p_invoice_id;
            SET p_result_message = 'SUCCESS: Đã ghi nhận hoàn tiền một phần.';
        END IF;
    END IF;

    COMMIT;
END$$

DELIMITER ;
```

---

## 4. Dữ liệu mẫu (Seed Data) & Kịch bản kiểm thử (Test Cases)

```sql
-- Dữ liệu mẫu (giả định station_id=1, connector_type_id=1, user_id=1, session_id=1 đã có ở Module A, B, C)
INSERT INTO tariffs (tariff_code, tariff_name, station_id, connector_type_id, currency, is_active) VALUES
('TRF-STD-GLOBAL', 'Biểu giá sạc tiêu chuẩn toàn hệ thống', NULL, NULL, 'VND', TRUE),
('TRF-DC-HN-V1',   'Biểu giá sạc nhanh DC Trạm Hà Nội V1', 1,    1,    'VND', TRUE);

INSERT INTO tariff_periods (tariff_id, period_name, start_time, end_time, price_per_kwh, idle_fee_per_min, valid_from, valid_to) VALUES
(2, 'OFF_PEAK', '00:00:00', '06:00:00', 2500.00, 1000.00, '2026-01-01 00:00:00', NULL),
(2, 'NORMAL',   '06:00:00', '17:00:00', 3800.00, 1500.00, '2026-01-01 00:00:00', NULL),
(2, 'PEAK',     '17:00:00', '21:00:00', 5200.00, 2000.00, '2026-01-01 00:00:00', NULL),
(2, 'NORMAL',   '21:00:00', '23:59:59', 3800.00, 1500.00, '2026-01-01 00:00:00', NULL);

INSERT INTO invoices (
    invoice_number, session_id, user_id, applied_tariff_id,
    total_kwh, applied_unit_price_avg, pricing_breakdown_json,
    energy_amount, idle_fee_amount, tax_rate, tax_amount, total_amount, status
) VALUES (
    'INV-20261224-0001', 1, 1, 2,
    20.000, 4500.00,
    JSON_ARRAY(
        JSON_OBJECT('tariff_period_id', 2, 'period_name', 'NORMAL', 'slice_start', '16:50:00', 'slice_end', '17:00:00', 'kwh', 10.000, 'unit_price', 3800.00, 'amount', 38000.00),
        JSON_OBJECT('tariff_period_id', 3, 'period_name', 'PEAK',   'slice_start', '17:00:00', 'slice_end', '17:10:00', 'kwh', 10.000, 'unit_price', 5200.00, 'amount', 52000.00)
    ),
    90000.00, 0.00, 8.00, 7200.00, 97200.00, 'UNPAID'
);

-- Test 1: Thanh toán một phần (50.000 / 97.200) -> kỳ vọng PARTIALLY_PAID
CALL sp_record_payment('PAY-20261224-0001', 1, 1, 'CHARGE', NULL, 50000.00, 'WALLET', 'TX-REF-001', @msg);
SELECT @msg;

-- Test 2: Chống thanh toán lặp (Idempotency)
CALL sp_record_payment('PAY-20261224-0001-DUP', 1, 1, 'CHARGE', NULL, 50000.00, 'WALLET', 'TX-REF-001', @msg);
SELECT @msg;

-- Test 3: Thanh toán phần còn lại (47.200) -> kỳ vọng PAID
CALL sp_record_payment('PAY-20261224-0002', 1, 1, 'CHARGE', NULL, 47200.00, 'QR_CODE', 'TX-REF-002', @msg);
SELECT @msg;
```