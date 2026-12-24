# MÔ TẢ PULL REQUEST #3 (TV4 · LÊ QUANG HUY)

## Mục tiêu PR

Hoàn thiện toàn bộ thiết kế đặc tả, sơ đồ ERD và **script SQL (MySQL 8.4 LTS)** cho **Module D: Biểu giá và Thanh toán** của hệ thống ChargeFlow.

## Các thay đổi chính

* **Đồng bộ Schema liên module:** Chuyển kiểu dữ liệu `tariffs.connector_type_id` sang `INT UNSIGNED` để khớp 100% với PK của bảng `connector_types` (Module A - TV1).
* **DDL & Ràng buộc:** Hoàn thiện 4 bảng `tariffs`, `tariff_periods`, `invoices`, `payments` kèm đầy đủ PK, FK (`ON DELETE RESTRICT`), `UNIQUE`, `CHECK`, `DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP` cho `updated_at` và các index tra cứu.
* **Nghiệp vụ nâng cao & An toàn giao dịch:**
  * Cơ chế **chia tỷ lệ kWh tuyến tính** qua ranh giới khung giờ đổi giá (`pricing_breakdown_json`).
  * **Đóng băng snapshot giá** trên `invoices` (không sửa đè biểu giá cũ).
  * **Tuần tự hóa giao dịch thanh toán** bằng `SELECT ... FOR UPDATE` trong `TRANSACTION` chống race condition vượt hạn mức hóa đơn.
  * Hỗ trợ **thanh toán một phần** (`PARTIALLY_PAID`), **hoàn tiền** (`payment_type = 'REFUND'`, tự tham chiếu `refund_of_payment_id`) và **chống thanh toán lặp (Idempotency)** thông qua `UNIQUE (transaction_ref)`.
* **Phân tách vai trò người dùng:** Tách rõ `invoices.user_id` (chủ hóa đơn) và `payments.payer_user_id` (người thực hiện thanh toán).
* **Dữ liệu mẫu & Kiểm thử:** Bổ sung seed data và các test case kiểm tra thanh toán một phần, thanh toán lặp (idempotency), vượt hạn mức và hoàn tiền.

## Checklist trước khi Merge

* \[x\] Đã cập nhật (merge/rebase) commit mới nhất từ `main`.
* \[x\] Đã khớp kiểu dữ liệu `connector_type_id` (`INT UNSIGNED`) với Module A.
* \[x\] Script SQL chạy sạch trên MySQL 8.4.
* \[x\] Đã đính kèm file nguồn `erd_module_D.drawio` và tài liệu `module_D_pricing_billing.md`.

---

## Lệnh Git đồng bộ nhánh & đẩy lên GitHub

```bash
git fetch origin
git rebase origin/main
git add sql/module_D_script_sql_va_kiem_thu.md docs/mo_ta_PR3_TV4.md docs/module_D_pricing_billing.md docs/erd_module_D.drawio
git commit -m "feat(module-d): hoan thien DDL MySQL 8.4, dong bo connector_type_id INT UNSIGNED, idempotency va mo ta PR #3"
git push
```