# hpc-toolkit

Linux tuning scripts and configs for HPC GPU nodes — NUMA, huge pages, CPU governors, InfiniBand, RoCE, and production sysctl/limits templates.

---

## Contents

### `hpc/` — Node tuning
| Script | What it does |
|---|---|
| `numa-check.sh` | NUMA topology: CPUs, memory, GPU affinity, IB affinity per node |
| `hugepages-setup.sh` | Configure 2MB or 1GB huge pages with NUMA breakdown + persistence |
| `cpu-perf-mode.sh` | Set performance governor, disable C-states C2+, enable turbo boost |

### `networking/` — InfiniBand & network
| Script | What it does |
|---|---|
| `ib-check.sh` | IB port state, speed, and error counters (ibstat + perfquery) |
| `net-tune.sh` | Apply/persist high-throughput sysctl network settings (BBR, large buffers, RoCE) |

### `configs/` — Drop-in config templates
| File | Where to put it |
|---|---|
| `sysctl-hpc.conf` | `/etc/sysctl.d/90-hpc.conf` |
| `limits-hpc.conf` | `/etc/security/limits.d/90-hpc.conf` |

---

## Quick usage

```bash
git clone https://github.com/pk-unix/hpc-toolkit.git
cd hpc-toolkit
chmod +x hpc/*.sh networking/*.sh

# Check NUMA topology and GPU/IB affinity
./hpc/numa-check.sh

# Set performance mode (requires root)
sudo ./hpc/cpu-perf-mode.sh

# Configure huge pages (root, persistent)
sudo ./hpc/hugepages-setup.sh --count 4096 --persistent

# Check InfiniBand link health
./networking/ib-check.sh
./networking/ib-check.sh --watch   # refresh every 5s

# Apply network tunings (root)
sudo ./networking/net-tune.sh --apply

# Apply drop-in configs
sudo cp configs/sysctl-hpc.conf /etc/sysctl.d/90-hpc.conf && sudo sysctl --system
sudo cp configs/limits-hpc.conf /etc/security/limits.d/90-hpc.conf
```

## Requirements

- Bash 4+, root for tuning scripts
- `numactl` for NUMA checks
- `ibstat`, `perfquery` for InfiniBand checks (from `infiniband-diags` package)
- `nvidia-smi` for GPU affinity in `numa-check.sh` (optional)

## Related

- **[gpu-toolkit](https://github.com/pk-unix/gpu-toolkit)** — GPU diagnostics and Xid monitoring
- **[slurm-node-watcher](https://github.com/pk-unix/slurm-node-watcher)** — SLURM node auto-drain on faults
