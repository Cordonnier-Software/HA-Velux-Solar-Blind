#!/bin/sh
# 1. Pick the serial device: SERIAL_DEVICE, else the first XIAO MG24 by-id link.
# 2. Allow the ser2net port only from ALLOW_HOSTS (space separated).
#    LAN clients keep their real source IP (docker DNAT). Anything relayed by
#    docker-proxy (localhost, other containers) arrives as the bridge gateway and
#    is refused, so test from the docker host via its LAN IP, not localhost.
#    Rules live in the container's own network namespace: no host firewall changes.
# 3. Run ser2net.
set -eu
PORT=${PORT:-4001}

if [ -z "${SERIAL_DEVICE:-}" ]; then
  SERIAL_DEVICE=$(ls /dev/serial/by-id/*XIAO_MG24* 2>/dev/null | head -1 || true)
fi
[ -n "$SERIAL_DEVICE" ] || { echo "No XIAO MG24 found under /dev/serial/by-id; set SERIAL_DEVICE"; exit 1; }
sed "s#@SERIAL_DEVICE@#$SERIAL_DEVICE#" /etc/ser2net/ser2net.yaml.tmpl > /etc/ser2net/ser2net.yaml
echo "serial device: $SERIAL_DEVICE"

if [ -n "${ALLOW_HOSTS:-}" ]; then
  iptables -F INPUT
  for h in $ALLOW_HOSTS; do
    iptables -A INPUT -p tcp --dport "$PORT" -s "$h" -j ACCEPT
  done
  iptables -A INPUT -p tcp --dport "$PORT" -j REJECT --reject-with tcp-reset
  echo "port $PORT allowed from: $ALLOW_HOSTS"
else
  echo "WARNING: ALLOW_HOSTS empty, port $PORT open to everyone"
fi

exec ser2net -d -c /etc/ser2net/ser2net.yaml
