FROM python:3.12-slim
WORKDIR /app
ENV LARDER_HOST=0.0.0.0 \
    PORT=8765 \
    LARDER_DATABASE=/data/larder.sqlite3 \
    PYTHONUNBUFFERED=1
RUN groupadd --system larder && useradd --system --gid larder larder \
    && mkdir /data && chown larder:larder /data
COPY --chmod=0444 server.py .
USER larder
EXPOSE 8765
HEALTHCHECK --interval=30s --timeout=4s CMD ["python", "-c", "import os, urllib.request; urllib.request.urlopen('http://127.0.0.1:' + os.environ['PORT'] + '/health', timeout=2).close()"]
CMD ["python", "server.py"]
