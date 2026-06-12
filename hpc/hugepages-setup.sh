#!/bin/bash
# Configure huge pages for HPC workloads.
# Supports 2MB (default) and 1GB (persistent) huge pages.
#
# Usage:
#   ./hugepages-setup.sh --count 4096          # set 4096 x 2MB pages
#   ./hugepages-setup.sh --1gb --count 16      # set 16 x 1GB pages
#   ./hugepages-setup.sh --status              # show current state
#   ./hugepages-setup.sh --persistent          # also add to /etc/sysctl.d/

set -euo pipefail

RED='\033[0;31m'; GRN='\033[0;32m'; YEL='\033[0;33m'; RST='\033[0m'

usage() {
    echo "Usage: $0 [--count N] [--1gb] [--status] [--persistent]"
    exit 1
}

STATUS=0; COUNT=0; USE_1GB=0; PERSISTENT=0
while [[ $# -gt 0 ]]; do
    case $1 in
        --status)     STATUS=1 ;;
        --count)      COUNT=$2; shift ;;
        --1gb)        USE_1GB=1 ;;
        --persistent) PERSISTENT=1 ;;
        *)            usage ;;
    esac
    shift
done

show_status() {
    echo "=== Huge Pages Status: $(hostname) ==="
    echo ""
    echo "2MB huge pages:"
    grep -E "HugePages_|Hugepagesize:" /proc/meminfo | grep -v "1048576"
    echo ""
    echo "1GB huge pages:"
    grep "1048576" /proc/meminfo || echo "  (none configured)"
    echo ""
    echo "Huge page mounts:"
    mount | grep hugetlbfs || echo "  (none)"
    echo ""
    echo "NUMA breakdown:"
    for node in /sys/devices/system/node/node*/hugepages/hugepages-*/; do
        [[ -d "$node" ]] || continue
        total=$(cat "$node/nr_hugepages" 2>/dev/null || echo 0)
        free=$(cat  "$node/free_hugepages" 2>/dev/null || echo 0)
        [[ $total -gt 0 ]] && echo "  $node  total=$total  free=$free"
    done
}

if [[ $STATUS -eq 1 ]]; then
    show_status
    exit 0
fi

[[ $COUNT -eq 0 ]] && usage
[[ $EUID -ne 0 ]]  && { echo -e "${RED}Run as root.${RST}"; exit 1; }

if [[ $USE_1GB -eq 1 ]]; then
    SIZE="hugepages-1048576kB"
    SYSCTL_KEY="vm.nr_hugepages_mempolicy"
    PAGE_SIZE="1GB"
else
    SIZE="hugepages-2048kB"
    SYSCTL_KEY="vm.nr_hugepages"
    PAGE_SIZE="2MB"
fi

echo -e "${YEL}Setting $COUNT x $PAGE_SIZE huge pages…${RST}"
echo "$COUNT" > /proc/sys/vm/nr_hugepages

actual=$(grep "^HugePages_Total:" /proc/meminfo | awk '{print $2}')
if [[ "$actual" -lt "$COUNT" ]]; then
    echo -e "${YEL}Warning: only $actual of $COUNT pages allocated (memory fragmentation?).${RST}"
    echo "Try: echo 3 > /proc/sys/vm/drop_caches && re-run"
else
    echo -e "${GRN}✓  $actual x $PAGE_SIZE huge pages allocated.${RST}"
fi

if [[ $PERSISTENT -eq 1 ]]; then
    conf="/etc/sysctl.d/90-hugepages.conf"
    echo "$SYSCTL_KEY = $COUNT" > "$conf"
    echo -e "${GRN}✓  Written to $conf (persistent across reboots).${RST}"
fi

show_status
