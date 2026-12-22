#!/bin/sh
# Tao ha tang khoa cong khai (PKI) cho lab MiniShop - Bai 3, 4. Chay TRONG may tools
# (xem 02_tao_pki.sh). Ket qua o /pki/out. KHOA RIENG CHI DUNG TRONG LAB.
#   - Root CA noi bo "MiniShop Lab Root CA"     -> ky chung thu may chu
#   - CA doi tac "MiniShop Partner CA" (rieng) -> ky chung thu client cho mTLS
#   - Khoa ky JWT ES256 cho API (Bai 4)
set -eu
OUT=/pki/out
DOMAIN=shop.minishop.lab
mkdir -p "$OUT/server" "$OUT/partner-ca/issued" "$OUT/clients"
cd "$OUT"

if [ -f root-ca.pem ]; then echo "Da co PKI trong $OUT, bo qua (xoa thu muc out de tao lai)."; exit 0; fi

# 1. Root CA noi bo (ECDSA P-256, 10 nam - chi dung trong lab)
openssl ecparam -name prime256v1 -genkey -noout -out root-ca.key
openssl req -x509 -new -key root-ca.key -sha256 -days 3650 -out root-ca.pem \
  -subj "/O=MiniShop Lab/CN=MiniShop Lab Root CA" \
  -addext "basicConstraints=critical,CA:true,pathlen:0" \
  -addext "keyUsage=critical,keyCertSign,cRLSign"

# 2. Chung thu may chu: 90 ngay, SAN dung ten mien, chi dung cho serverAuth
openssl ecparam -name prime256v1 -genkey -noout -out server/server.key
openssl req -new -key server/server.key -out server/server.csr -subj "/CN=$DOMAIN"
cat > server/ext.cnf <<EOF
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature
extendedKeyUsage=serverAuth
subjectAltName=DNS:$DOMAIN,DNS:api.minishop.lab
EOF
openssl x509 -req -in server/server.csr -CA root-ca.pem -CAkey root-ca.key \
  -CAcreateserial -days 90 -sha256 -extfile server/ext.cnf -out server/server.pem
cat server/server.pem > server/fullchain.pem   # Root khong gui kem; neu co CA trung gian thi noi them vao day

# 3. CA doi tac (tach rieng khoi Root CA cua may chu)
openssl ecparam -name prime256v1 -genkey -noout -out partner-ca/partner-ca.key
openssl req -x509 -new -key partner-ca/partner-ca.key -sha256 -days 1825 \
  -out partner-ca/partner-ca.pem -subj "/O=MiniShop Lab/CN=MiniShop Partner CA" \
  -addext "basicConstraints=critical,CA:true,pathlen:0" \
  -addext "keyUsage=critical,keyCertSign,cRLSign"
: > partner-ca/index.txt
echo 1000 > partner-ca/serial
echo 1000 > partner-ca/crlnumber

# 4. Chung thu client cho hai doi tac giao van
for p in giaohangnhanh vanchuyenb; do
  openssl ecparam -name prime256v1 -genkey -noout -out clients/$p.key
  openssl req -new -key clients/$p.key -out clients/$p.csr -subj "/O=$p/CN=$p"
  openssl ca -batch -config /pki/openssl-ca.cnf -extensions client_ext \
    -in clients/$p.csr -out clients/$p.pem 2>/dev/null
done

# 5. CRL ban dau (chua thu hoi chung thu nao)
openssl ca -config /pki/openssl-ca.cnf -gencrl -out partner-ca/partner-ca.crl 2>/dev/null

# 6. Chung thu client gia mao: tu ky, khong do Partner CA cap
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 30 \
  -keyout clients/giamao.key -out clients/giamao.pem -subj "/O=giaohangnhanh/CN=giaohangnhanh" 2>/dev/null

# 7. Khoa ky JWT (ES256) cho API: chi gan vao container api
mkdir -p jwt
openssl ecparam -name prime256v1 -genkey -noout | openssl pkcs8 -topk8 -nocrypt -out jwt/jwt_private.pem
chmod 644 jwt/jwt_private.pem   # container api can doc; tren may that phai la 600 va dung trinh quan ly bi mat (Bai 6)

chmod 644 *.pem server/*.pem partner-ca/*.pem partner-ca/*.crl clients/*.pem
chmod 644 server/server.key   # Nginx trong container can doc; tren may that phai la 600 va thuoc root
echo "Da tao PKI:"
openssl x509 -in server/server.pem -noout -subject -issuer -enddate -ext subjectAltName
