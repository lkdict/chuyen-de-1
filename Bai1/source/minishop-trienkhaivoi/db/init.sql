-- Du lieu GIA DINH cho lab MiniShop (khong phai du lieu that).
CREATE TABLE products  (id SERIAL PRIMARY KEY, name TEXT, price INTEGER);
CREATE TABLE customers (id SERIAL PRIMARY KEY, full_name TEXT, phone TEXT, address TEXT, email TEXT);
CREATE TABLE orders    (id SERIAL PRIMARY KEY, customer_id INTEGER REFERENCES customers(id),
                        total INTEGER, status TEXT);
CREATE TABLE admin_users (id SERIAL PRIMARY KEY, username TEXT, password_md5 TEXT);

INSERT INTO products (name, price) VALUES
  ('Tai nghe Bluetooth', 450000), ('Sac du phong 10000mAh', 320000),
  ('Ban phim co', 890000), ('Chuot khong day', 250000);

INSERT INTO customers (full_name, phone, address, email) VALUES
  ('Nguyen Van A', '0900000001', '1 Duong Gia Dinh, TP Mau', 'a@example.test'),
  ('Tran Thi B',   '0900000002', '2 Duong Gia Dinh, TP Mau', 'b@example.test'),
  ('Le Van C',     '0900000003', '3 Duong Gia Dinh, TP Mau', 'c@example.test');

INSERT INTO orders (customer_id, total, status) VALUES
  (1, 450000, 'paid'), (2, 1210000, 'paid'), (3, 250000, 'pending');

-- Mat khau 'admin123' bam MD5 khong salt: loi luu tru da hoc o Nhap mon Bai 3.
INSERT INTO admin_users (username, password_md5) VALUES
  ('admin', '0192023a7bbd73250516f069df18b500');
