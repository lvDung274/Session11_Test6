CREATE TABLE accounts (
                          account_id SERIAL PRIMARY KEY,
                          owner_name VARCHAR(100),
                          balance NUMERIC(12,2),
                          status VARCHAR(10) DEFAULT 'ACTIVE'
);

CREATE TABLE transactions (
                              trans_id SERIAL PRIMARY KEY,
                              from_account INT REFERENCES accounts(account_id),
                              to_account INT REFERENCES accounts(account_id),
                              amount NUMERIC(12,2),
                              status VARCHAR(20) DEFAULT 'PENDING',
                              created_at TIMESTAMP DEFAULT NOW()
);

INSERT INTO accounts (owner_name, balance, status) VALUES ('Tài khoản A', 2000.00, 'ACTIVE');
INSERT INTO accounts (owner_name, balance, status) VALUES ('Tài khoản B', 1000.00, 'ACTIVE');

DO $$
    DECLARE
        v_from_id INT := 1;
        v_to_id INT := 2;
        v_amount NUMERIC(12,2) := 500.00;

        v_from_balance NUMERIC(12,2);
        v_from_status VARCHAR(10);
        v_to_status VARCHAR(10);
        v_trans_id INT;
    BEGIN
        -- 1. Khóa cả hai tài khoản theo thứ tự ID tăng dần để tránh Deadlock
        IF v_from_id < v_to_id THEN
            SELECT balance, status INTO v_from_balance, v_from_status
            FROM accounts WHERE account_id = v_from_id FOR UPDATE;

            SELECT status INTO v_to_status
            FROM accounts WHERE account_id = v_to_id FOR UPDATE;
        ELSE
            SELECT status INTO v_to_status
            FROM accounts WHERE account_id = v_to_id FOR UPDATE;

            SELECT balance, status INTO v_from_balance, v_from_status
            FROM accounts WHERE account_id = v_from_id FOR UPDATE;
        END IF;

        -- 2. Kiểm tra tính hợp lệ
        IF v_from_status <> 'ACTIVE' THEN
            RAISE EXCEPTION 'Tài khoản gửi không hoạt động!';
        END IF;

        IF v_to_status <> 'ACTIVE' THEN
            RAISE EXCEPTION 'Tài khoản nhận không hoạt động hoặc đã bị khóa!';
        END IF;

        IF v_from_balance < v_amount THEN
            RAISE EXCEPTION 'Số dư tài khoản gửi không đủ để chuyển!';
        END IF;

        -- 3. Tạo bản ghi giao dịch với status ban đầu là 'PENDING'
        INSERT INTO transactions (from_account, to_account, amount, status)
        VALUES (v_from_id, v_to_id, v_amount, 'PENDING')
        RETURNING trans_id INTO v_trans_id;

        -- 4. Cập nhật số dư tài khoản gửi và nhận
        UPDATE accounts SET balance = balance - v_amount WHERE account_id = v_from_id;
        UPDATE accounts SET balance = balance + v_amount WHERE account_id = v_to_id;

        -- 5. Cập nhật trạng thái giao dịch thành 'COMPLETED'
        UPDATE transactions SET status = 'COMPLETED' WHERE trans_id = v_trans_id;

        RAISE NOTICE 'Chuyển tiền thành công! Mã giao dịch: %', v_trans_id;

    EXCEPTION WHEN OTHERS THEN
        -- Nếu có bất kỳ lỗi nào xảy ra, tự động ROLLBACK toàn bộ
        RAISE NOTICE 'Giao dịch thất bại: %. Đang thực hiện ROLLBACK...', SQLERRM;
        RAISE EXCEPTION '%', SQLERRM;
    END $$;

UPDATE accounts SET status = 'LOCKED' WHERE account_id = 2;

SELECT * FROM accounts;