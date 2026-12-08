FROM debian:trixie-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends ser2net iptables \
 && rm -rf /var/lib/apt/lists/*
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
# ser2net -d: foreground, log to stderr (docker logs)
ENTRYPOINT ["/entrypoint.sh"]
