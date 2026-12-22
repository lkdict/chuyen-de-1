# May "ke tan cong tu Internet" / "doi tac" / "cong thanh toan" cho lab.
FROM alpine:3
RUN apk add --no-cache nmap nmap-scripts curl redis postgresql16-client openssl \
    python3 py3-jwt py3-cryptography jq
COPY jwt_tool.py /usr/local/bin/jwt_tool
RUN chmod 755 /usr/local/bin/jwt_tool
ENTRYPOINT ["/bin/sh"]
