FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
USER 65534
# One worker: the DPoP replay list is in memory
CMD ["gunicorn", "--bind", "0.0.0.0:9000", "--workers", "1", "--threads", "8", "--access-logfile", "-", "app:app"]
