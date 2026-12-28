# WatchState — TOS 7 Docker compose (chapter 9).
# Image tag and per-architecture manifest digest come from image-lock.json.
# Do not put comments inside the volumes or ports sequences.

version: "3.8"

services:
  watchstate:
    image: docker.io/arabcoders/watchstate:v1.11.1@__MANIFEST_DIGEST__
    container_name: watchstate
    restart: unless-stopped
    init: true
    stop_grace_period: 30s
    cap_drop:
      - ALL
    security_opt:
      - no-new-privileges:true
    user: "1000:1000"
    environment:
      - WS_DATA_PATH=/config
    volumes:
      - /Volume1/DockerAppData/watchstate/config:/config
    ports:
      - "18080:8080"
    healthcheck:
      test: ["CMD", "curl", "-fsS", "http://127.0.0.1:8080/v1/api/system/healthcheck"]
      interval: 30s
      timeout: 10s
      retries: 5
      start_period: 90s
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "3"
    deploy:
      resources:
        limits:
          cpus: "2.0"
          memory: 2048M
        reservations:
          cpus: "0.25"
          memory: 256M

x-app-meta:
  web:
    port: 18080
    protocol: http
