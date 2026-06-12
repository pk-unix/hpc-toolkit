#!/bin/bash
# NUMA topology summary — CPUs, memory, and GPU affinity per node.
# Useful before pinning MPI ranks or GPU workloads to NUMA domains.
#
# Usage:  ./numa-check.sh

set -euo pipefail

CYN='\033[0;36m'; GRN='\033[0;32m'; YEL='\033[0;33m'; RST='\033[0m'

echo "=== NUMA Topology: $(hostname) ==="
echo ""

# ── NUMA nodes + CPUs + memory ─────────────────────────────────────────────
echo -e "${CYN}NUMA nodes:${RST}"
numactl --hardware 2>/dev/null || lscpu | grep -E "NUMA|Socket|Core"
echo ""

# ── CPU → NUMA mapping ─────────────────────────────────────────────────────
echo -e "${CYN}CPU cores per NUMA node:${RST}"
for node in /sys/devices/system/node/node*/; do
    n=$(basename "$node")
    cpus=$(cat "$node/cpulist" 2>/dev/null || echo "?")
    mem_kb=$(cat "$node/meminfo" 2>/dev/null | grep "MemTotal" | awk '{print $4}')
    mem_gb=$(( ${mem_kb:-0} / 1024 / 1024 ))
    echo "  $n: CPUs $cpus  —  ${mem_gb} GB"
done
echo ""

# ── GPU → NUMA affinity ────────────────────────────────────────────────────
if command -v nvidia-smi &>/dev/null; then
    echo -e "${CYN}GPU NUMA affinity:${RST}"
    nvidia-smi --query-gpu=index,name,pci.bus_id --format=csv,noheader | \
    while IFS=',' read -r idx name pci; do
        pci=$(echo "$pci" | xargs | tr '[:upper:]' '[:lower:]')
        # Find NUMA node via sysfs PCI path
        numa_node=$(cat "/sys/bus/pci/devices/$pci/numa_node" 2>/dev/null || echo "?")
        printf "  GPU %-2s  %-35s  NUMA node %s\n" \
            "$(echo $idx|xargs)" "$(echo $name|xargs)" "$numa_node"
    done
    echo ""
fi

# ── InfiniBand → NUMA affinity ─────────────────────────────────────────────
if ls /sys/class/infiniband/ &>/dev/null 2>&1; then
    echo -e "${CYN}InfiniBand → NUMA affinity:${RST}"
    for ib in /sys/class/infiniband/*/; do
        dev=$(basename "$ib")
        # Get underlying PCI device
        pci=$(readlink -f "$ib/device" 2>/dev/null | xargs basename || echo "")
        numa_node=$(cat "/sys/bus/pci/devices/$pci/numa_node" 2>/dev/null || echo "?")
        echo "  $dev  →  NUMA node $numa_node"
    done
    echo ""
fi

# ── Recommendation ─────────────────────────────────────────────────────────
echo -e "${YEL}Tip: bind workloads with:  numactl --cpunodebind=<N> --membind=<N> <cmd>${RST}"
echo -e "${YEL}Or set in MPI:             mpirun --map-by ppr:1:numa:pe=<cpus_per_rank>${RST}"
