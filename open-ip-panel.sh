#!/usr/bin/env bash
# IP Panel - local IP helper (Linux / macOS)
# usage: bash open-ip-panel.sh    (add --dry to just print the URL)
PAGE_URL="https://fncl957.github.io/ip-panel/"

# 1) find the interface that is actually used for outbound traffic
IFACE=$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
if [ -z "$IFACE" ]; then
  IFACE=$(ip -4 route show default 2>/dev/null | awk '{print $5; exit}')
fi
if [ -z "$IFACE" ]; then
  IFACE=$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')   # macOS fallback
fi
if [ -z "$IFACE" ]; then
  echo "Could not detect the network interface. Type it (e.g. eth0):"
  read -r IFACE
fi

# 2) read IPv4 + MAC of that interface
IP=$(ip -4 addr show dev "$IFACE" 2>/dev/null | awk '/inet /{sub(/\/.*/,"",$2); print $2; exit}')
if [ -z "$IP" ]; then
  IP=$(ifconfig "$IFACE" 2>/dev/null | awk '/inet /{print $2; exit}' | sed 's/addr://')
fi

# 2b) 169.254 link-local means no DHCP: take the first normal IPv4 instead
case "$IP" in
  169.254.*|"")
    ALT=$(ip -4 -o addr show scope global 2>/dev/null | awk '$4 !~ /^169\.254\./ {sub(/\/.*/,"",$4); print $2, $4; exit}')
    if [ -n "$ALT" ]; then
      IFACE=$(echo "$ALT" | awk '{print $1}')
      IP=$(echo "$ALT" | awk '{print $2}')
    fi
    ;;
esac
MAC=$(ip link show dev "$IFACE" 2>/dev/null | awk '/link\/ether/{print $2; exit}')
if [ -z "$MAC" ]; then
  MAC=$(ifconfig "$IFACE" 2>/dev/null | awk '/ether/{print $2; exit}')
fi
MAC=$(echo "$MAC" | tr 'a-f' 'A-F' | tr ':' '-')
GW=$(ip route show default dev "$IFACE" 2>/dev/null | awk '{print $3; exit}')
if [ -z "$GW" ] && ! command -v ip >/dev/null 2>&1; then GW=$(netstat -rn 2>/dev/null | awk '/^default/{print $2; exit}'); fi   # macOS only
HOST=$(hostname 2>/dev/null)

URL="${PAGE_URL}?ip=${IP}&mac=${MAC}&host=${HOST}&gw=${GW}"

if [ "$1" = "--dry" ]; then
  echo "$URL"
  exit 0
fi

echo "interface : $IFACE"
echo "IP        : $IP"
echo "MAC       : $MAC"
echo "gateway   : $GW"
echo "hostname  : $HOST"
echo "URL       : $URL"
echo ""

if [ -n "$DISPLAY$WAYLAND_DISPLAY" ]; then
  if command -v xdg-open >/dev/null 2>&1; then xdg-open "$URL" >/dev/null 2>&1 & exit 0; fi
  if command -v gio >/dev/null 2>&1; then gio open "$URL" >/dev/null 2>&1 & exit 0; fi
  if command -v open >/dev/null 2>&1; then open "$URL" >/dev/null 2>&1 & exit 0; fi
fi

echo "No GUI browser here. Open the URL above in a browser to finish."
