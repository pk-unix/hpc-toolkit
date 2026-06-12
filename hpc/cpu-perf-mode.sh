#!/bin/bash
# Set CPU frequency governor to 'performance' on all cores.
# Also disables CPU C-states and enables turbo boost for low-latency HPC.
#
# Usage:
#   ./cpu-perf-mode.sh              # set performance mode
#   ./cpu-perf-mode.sh --status     # show current governors
#   ./cpu-perf-mode.sh --powersave  # restore powersave (after job)

set -euo pipefail

RED='\033[0;31m'; GRN='\033[0;32m'; YEL='\033[0;33m'; RST='\033[0m'

[[ $EUID -ne 0 ]] && { echo -e "${RED}Run as root.${RST}"; exit 1; }

MODE="${1:-performance}"

show_status() {
    echo "=== CPU Governor Status ==="
    echo ""
    echo "Current governors (unique):"
    sort -u /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor 2>/dev/null \
        | uniq -c || echo "  (cpufreq not available)"
    echo ""
    echo "Turbo boost:"
    if [[ -f /sys/devices/system/cpu/intel_pstate/no_turbo ]]; then
        val=$(cat /sys/devices/system/cpu/intel_pstate/no_turbo)
        [[ $val -eq 0 ]] && echo "  Enabled" || echo "  Disabled"
    elif [[ -f /sys/devices/system/cpu/cpufreq/boost ]]; then
        val=$(cat /sys/devices/system/cpu/cpufreq/boost)
        [[ $val -eq 1 ]] && echo "  Enabled" || echo "  Disabled"
    else
        echo "  Unknown"
    fi
    echo ""
    echo "C-state limits (cpu0):"
    for state in /sys/devices/system/cpu/cpu0/cpuidle/state*/; do
        name=$(cat "$state/name"     2>/dev/null || echo "?")
        dis=$(cat  "$state/disable"  2>/dev/null || echo "?")
        lat=$(cat  "$state/latency"  2>/dev/null || echo "?")
        printf "  %-6s  disabled=%-1s  latency=%s us\n" "$name" "$dis" "$lat"
    done
}

if [[ "$MODE" == "--status" ]]; then
    show_status; exit 0
fi

GOV="performance"
[[ "$MODE" == "--powersave" ]] && GOV="powersave"

echo -e "${YEL}Setting governor → $GOV on all CPUs…${RST}"
for cpu in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    echo "$GOV" > "$cpu" 2>/dev/null || true
done

# Disable C-states beyond C1 for performance mode (re-enable for powersave)
if [[ "$GOV" == "performance" ]]; then
    for state in /sys/devices/system/cpu/cpu*/cpuidle/state[2-9]/disable; do
        echo 1 > "$state" 2>/dev/null || true
    done
    # Enable turbo
    [[ -f /sys/devices/system/cpu/intel_pstate/no_turbo ]] && echo 0 > /sys/devices/system/cpu/intel_pstate/no_turbo
    [[ -f /sys/devices/system/cpu/cpufreq/boost ]]         && echo 1 > /sys/devices/system/cpu/cpufreq/boost
    echo -e "${GRN}✓  Performance mode: C-states C2+ disabled, turbo on.${RST}"
else
    for state in /sys/devices/system/cpu/cpu*/cpuidle/state[2-9]/disable; do
        echo 0 > "$state" 2>/dev/null || true
    done
    echo -e "${GRN}✓  Powersave mode: C-states restored.${RST}"
fi

echo ""
show_status
