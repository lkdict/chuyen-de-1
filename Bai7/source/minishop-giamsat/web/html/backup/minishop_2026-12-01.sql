-- Ban sao luu GIA DINH, de quen trong thu muc web luc trien khai (loi cau hinh minh hoa).
-- pg_dump minishop > minishop_2026-12-01.sql
COPY customers (id, full_name, phone, address, email) FROM stdin;
1	Nguyen Van A	0900000001	1 Duong Gia Dinh, TP Mau	a@example.test
2	Tran Thi B	0900000002	2 Duong Gia Dinh, TP Mau	b@example.test
\.
