FROM python:3.12.8-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY common.py app.py app_v1.py ./
EXPOSE 5000
# API_APP=app_v1 chay ban co loi (truoc); mac dinh "app" la ban da sua (sau).
CMD ["sh", "-c", "exec gunicorn -w 2 -b 0.0.0.0:5000 ${API_APP:-app}:app"]
