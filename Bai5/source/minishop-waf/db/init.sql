-- Du lieu GIA DINH cho lab MiniShop Bai 4 (khong phai du lieu that).
-- Mat khau bam PBKDF2-SHA256, 600000 vong lap, salt rieng (dinh dang: thuat_toan$vong$salt$bam).
CREATE TABLE products  (id SERIAL PRIMARY KEY, name TEXT, price INTEGER);
CREATE TABLE customers (id SERIAL PRIMARY KEY, full_name TEXT, phone TEXT, address TEXT,
                        email TEXT UNIQUE, password_hash TEXT, role TEXT DEFAULT 'customer');
CREATE TABLE orders    (id SERIAL PRIMARY KEY, customer_id INTEGER REFERENCES customers(id),
                        total INTEGER, status TEXT, partner TEXT);

INSERT INTO products (name, price) VALUES
  ('Tai nghe Bluetooth', 450000), ('Sac du phong 10000mAh', 320000),
  ('Ban phim co', 890000), ('Chuot khong day', 250000);

-- Mat khau lab: a@ MatKhauA-2026, b@ MatKhauB-2026, c@ MatKhauC-2026, admin@ QuanTri-2026
INSERT INTO customers (full_name, phone, address, email, password_hash, role) VALUES
  ('Nguyen Van A', '0900000001', '1 Duong Gia Dinh, TP Mau', 'a@example.test',
   'pbkdf2_sha256$600000$rDkaiDwYd7c5a/gngVmF7g==$4mTJmQ/+VJ6V4BNrj6trjO3MsjRBIfF4PSrId+PLAR0=', 'customer'),
  ('Tran Thi B',   '0900000002', '2 Duong Gia Dinh, TP Mau', 'b@example.test',
   'pbkdf2_sha256$600000$7fICAhRIIVPJhvqecD1g6g==$DczRLyJuamPQHNsmW3QJ6f0Jj/fBleYCfgCUslaawEM=', 'customer'),
  ('Le Van C',     '0900000003', '3 Duong Gia Dinh, TP Mau', 'c@example.test',
   'pbkdf2_sha256$600000$dDBXnT9d90W32OT1IXIUiQ==$xSjCLzq8CiwbBng2EItK97UmAz2AAldth6QRwxredbM=', 'customer'),
  ('Quan Tri Vien', '0900000009', 'Van phong MiniShop', 'admin@example.test',
   'pbkdf2_sha256$600000$b2FZULgx3lj46i+tlkpVuQ==$ln+XGAoqPWPTLHUGURi8tYxTVH5f4oO0STGMEfV9Y9w=', 'admin');

INSERT INTO orders (customer_id, total, status, partner) VALUES
  (1, 450000,  'paid',    'giaohangnhanh'),
  (2, 1210000, 'paid',    'vanchuyenb'),
  (3, 250000,  'pending', 'giaohangnhanh'),
  (1, 320000,  'pending', 'vanchuyenb');
