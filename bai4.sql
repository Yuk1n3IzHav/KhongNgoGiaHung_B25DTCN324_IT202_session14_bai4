USE RikkeiClinicDB
/*
Đầu vào 
IN p_patient_id INT: Mã bệnh nhân
IN p_amount DECIMAL(18,2): Số tiền thanh toán
Đầu ra 
p_message VARCHAR(100): Thông báo "Đã thanh toán thành công" hoặc "Lỗi: Số dư ví không đủ"
*/
/*
Chiến lược 1:
Chạy thẳng lệnh cập nhật trừ ví, giảm nợ
Nếu phát sinh lỗi hệ thống thì rely vào Exception mặc định để rollback.
Chiến lược 2:
Truy xuất số dư ví trước.
Nếu số dư < số tiền thanh toán hoặc dữ liệu không hợp lệ: rollback và trả về thông báo lỗi.
Chỉ commit khi dữ liệu hợp lệ và tất cả bước đều thành công.
Lựa chọn: Chiến lược 2 vì đảm bảo không thất thoát tiền và dữ liệu luôn nhất quán
*/
/*
Luồng xử lý
START TRANSACTION : chạy giao dịch
Lấy số dư ví hiện tại.
Nếu số dư < số tiền hoặc số tiền âm: ROLLBACK, trả về thông báo lỗi.
Nếu hợp lệ:
Trừ tiền trong ví.
Giảm trừ công nợ.
COMMIT: Trả về thông báo thành công.
*/

DELIMITER //

CREATE PROCEDURE OneTouchPayment( IN p_patient_id INT, IN p_amount DECIMAL(18,2), OUT p_message VARCHAR(100))
BEGIN
    DECLARE balance_check DECIMAL(18,2);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = 'Lỗi: Hệ thống gặp sự cố!';
    END;
    
    SELECT balance INTO balance_check FROM Wallets WHERE patient_id = p_patient_id;
    
    START TRANSACTION;
    IF p_amount <= 0 THEN
        ROLLBACK;
        SET p_message = 'Lỗi: Số tiền thanh toán không hợp lệ';
    ELSEIF balance_check < p_amount THEN
        ROLLBACK;
        SET p_message = 'Lỗi: Số dư ví không đủ';
    ELSE
        UPDATE Wallets SET balance = balance - p_amount WHERE patient_id = p_patient_id;
        UPDATE Patient_Invoices SET total_due = total_due - p_amount WHERE patient_id = p_patient_id;
        
        COMMIT;
        SET p_message = 'Đã thanh toán thành công';
    END IF;
END //

DELIMITER ;
CALL OneTouchPayment(1, 500000, @msg);
SELECT @msg;
-- Vượt quá số dư
CALL OneTouchPayment(2, 200000, @msg);
SELECT @msg;
-- Kiểm lỗi 
CALL OneTouchPayment(1, -50000, @msg);
SELECT @msg;