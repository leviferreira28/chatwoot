# kzsign: KzChat's document service for its own signatures (pyHanko + LibreOffice).
# Fonts metric-compatible with Calibri/Cambria/Arial keep the .docx terms laid out as in Word.
FROM python:3.12-slim-bookworm
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 HOME=/tmp
RUN apt-get update \
  && apt-get install -y --no-install-recommends libreoffice-writer-nogui fonts-crosextra-carlito poppler-utils \
     fonts-crosextra-caladea fonts-liberation2 fonts-dejavu-core \
  && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY docx_fill.py documents.py server.py watermark.py ./
COPY assets ./assets
COPY test ./test
USER nobody
EXPOSE 8080
CMD ["python", "server.py"]
