#!/bin/bash
# InfiniBand link health check — port state, speed, error counters.
# Flags links that are down, degraded, or accumulating errors.
#
# Usage:
#   ./ib-check.sh             # all IB ports
#   ./ib-check.sh --errors    # show error counters only
#   ./ib-check.sh --watch     # refresh every 5s

set -euo pipefail

RED='\033[0;31m'; YEL='\033[0;33m'; GRN='\033[0;32m'; CYN='\033[0;36m'; RST='\033[0m'

ERRORS_ONLY=${1:-}
WATCH=0
[[ "${1:-}" == "--watch" ]] && WATCH=1

check_all() {
    echo "=== InfiniBand Status: $(hostname) @ $(date '+%H:%M:%S') ==="
    echo ""

    if ! command -v ibstat &>/dev/null; then
        echo "ibstat not found — trying sysfs fallback"
        for dev in /sys/class/infiniband/*/; do
            devname=$(basename "$dev")
            for port in "$dev/ports"/*/; do
                portnum=$(basename "$port")
                state=$(cat "$port/state"      2>/dev/null | awk '{print $2}')
                speed=$(cat "$port/rate"       2>/dev/null || echo "?")
                phys=$(cat  "$port/phys_state" 2>/dev/null | awk '{print $2}')
                printf "  %-12s port %s  state=%-10s  phys=%-10s  %s Gb/s\n" \
                    "$devname" "$portnum" "$state" "$phys" "$speed"
            done
        done
        return
    fi

    ibstat 2>/dev/null | awk '
        /^CA / { ca=$2 }
        /Port / { port=$2 }
        /State:/ { state=$2 }
        /Physical state:/ { phys=$3 }
        /Rate:/ { rate=$2 }
        /Link layer:/ {
            color = ""
            if (state != "Active") color = "\033[0;31m"
            printf "  %-15s port %s  state=%-10s  phys=%-15s  %s Gb/s  %s\n",
                ca, port, color state "\033[0m", phys, rate, $0
        }
    '
    echo ""

    # Error counters via perfquery
    if command -v perfquery &>/dev/null; then
        echo -e "${CYN}Error counters (non-zero only):${RST}"
        found=0
        ibstat 2>/dev/null | awk '/^CA /{ca=$2} /Port /{port=$2} /^$/{print ca,port}' | \
        while read -r ca port; do
            [[ -z "$ca" || -z "$port" ]] && continue
            out=$(perfquery -x "$ca" "$port" 2>/dev/null || true)
            errors=$(echo "$out" | grep -vE "^(#|PortSelect|CounterSelect|SymbolErrors|LinkDownedCounter|PortRcvErrors|PortXmitDiscards|PortXmitConstraintErrors|PortRcvConstraintErrors|LocalLinkIntegrityErrors|ExcessiveBufferOverrunErrors|VL15Dropped|PortXmitData|PortRcvData|PortXmitPkts|PortRcvPkts|PortXmitWait|QP1Dropped).*\. 0$" | grep -vE "^$" || true)
            if [[ -n "$errors" ]]; then
                echo -e "  ${YEL}$ca port $port:${RST}"; echo "$errors" | sed 's/^/    /'
                found=1
            fi
        done
        [[ $found -eq 0 ]] && echo -e "  ${GRN}✓  No errors${RST}"
    fi
}

if [[ $WATCH -eq 1 ]]; then
    while true; do clear; check_all; sleep 5; done
else
    check_all
fi
