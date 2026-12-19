#!/usr/bin/env python3
import ctypes
import glob
import json
import os
import sys
import time

PCI_DGPU_POWER = "/sys/bus/pci/devices/0000:01:00.0/power/runtime_status"
IGPU_DIR = "/sys/class/drm/card2/device"
IGPU_TEMP = "/sys/class/hwmon/hwmon5/temp1_input"
THERMAL_CPU = "/sys/class/thermal/thermal_zone0/temp"
CLK_TCK = os.sysconf("SC_CLK_TCK")


class NvmlUtil(ctypes.Structure):
    _fields_ = [("gpu", ctypes.c_uint), ("memory", ctypes.c_uint)]


class NvmlMem(ctypes.Structure):
    _fields_ = [
        ("total", ctypes.c_ulonglong),
        ("free", ctypes.c_ulonglong),
        ("used", ctypes.c_ulonglong),
    ]


class PersistentNvml:
    def __init__(self):
        self._lib = None
        self._ready = False
        self._handle = ctypes.c_void_p()
        self._name = "RTX 5060"
        try:
            lib = ctypes.CDLL("libnvidia-ml.so.1")
            lib.nvmlInit_v2.restype = ctypes.c_int
            lib.nvmlShutdown.restype = ctypes.c_int
            lib.nvmlDeviceGetHandleByIndex_v2.argtypes = [ctypes.c_uint, ctypes.POINTER(ctypes.c_void_p)]
            lib.nvmlDeviceGetHandleByIndex_v2.restype = ctypes.c_int
            lib.nvmlDeviceGetName.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_uint]
            lib.nvmlDeviceGetName.restype = ctypes.c_int
            lib.nvmlDeviceGetUtilizationRates.argtypes = [ctypes.c_void_p, ctypes.POINTER(NvmlUtil)]
            lib.nvmlDeviceGetUtilizationRates.restype = ctypes.c_int
            lib.nvmlDeviceGetMemoryInfo.argtypes = [ctypes.c_void_p, ctypes.POINTER(NvmlMem)]
            lib.nvmlDeviceGetMemoryInfo.restype = ctypes.c_int
            lib.nvmlDeviceGetTemperature.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.POINTER(ctypes.c_uint)]
            lib.nvmlDeviceGetTemperature.restype = ctypes.c_int
            self._lib = lib
        except Exception:
            self._lib = None

    def _ensure_init(self):
        if self._lib is None:
            return False
        if self._ready:
            return True
        if self._lib.nvmlInit_v2() != 0:
            return False
        h = ctypes.c_void_p()
        if self._lib.nvmlDeviceGetHandleByIndex_v2(0, ctypes.byref(h)) != 0:
            self._lib.nvmlShutdown()
            return False
        self._handle = h
        buf = ctypes.create_string_buffer(96)
        if self._lib.nvmlDeviceGetName(h, buf, 96) == 0:
            nm = buf.value.decode("utf-8", "ignore").replace("NVIDIA GeForce ", "").replace(" Laptop GPU", "").strip()
            if nm:
                self._name = nm
        self._ready = True
        return True

    def shutdown(self):
        if self._lib is not None and self._ready:
            try:
                self._lib.nvmlShutdown()
            except Exception:
                pass
        self._ready = False
        self._handle = ctypes.c_void_p()

    def poll(self):
        if not self._ensure_init():
            return None
        util = NvmlUtil()
        mem = NvmlMem()
        temp = ctypes.c_uint()
        rc_u = self._lib.nvmlDeviceGetUtilizationRates(self._handle, ctypes.byref(util))
        rc_m = self._lib.nvmlDeviceGetMemoryInfo(self._handle, ctypes.byref(mem))
        rc_t = self._lib.nvmlDeviceGetTemperature(self._handle, 0, ctypes.byref(temp))
        if rc_u != 0 or rc_m != 0 or rc_t != 0:
            self.shutdown()
            return None
        return {
            "name": self._name,
            "usage": int(util.gpu),
            "vram_used": int(mem.used // (1024 * 1024)),
            "vram_total": int(mem.total // (1024 * 1024)),
            "temp": int(temp.value),
        }


def read_text(path):
    try:
        with open(path, "r") as f:
            return f.read().strip()
    except Exception:
        return ""


def read_int(path, default=0):
    s = read_text(path)
    if not s:
        return default
    try:
        return int(s)
    except Exception:
        return default


def read_cpu(prev_total, prev_idle):
    line = read_text("/proc/stat").split("\n", 1)[0]
    parts = line.split()
    if len(parts) < 5 or parts[0] != "cpu":
        return 0, prev_total, prev_idle
    vals = [float(x) for x in parts[1:]]
    total = sum(vals)
    idle = vals[3] + (vals[4] if len(vals) > 4 else 0.0)
    pct = 0
    if prev_total > 0 and total > prev_total:
        dt = total - prev_total
        di = idle - prev_idle
        pct = max(0, min(100, round(((dt - di) / dt) * 100)))
    return pct, total, idle


def read_mem():
    m_total = 0
    m_avail = 0
    try:
        with open("/proc/meminfo", "r") as f:
            for line in f:
                if line.startswith("MemTotal:"):
                    m_total = int(line.split()[1])
                elif line.startswith("MemAvailable:"):
                    m_avail = int(line.split()[1])
                if m_total and m_avail:
                    break
    except Exception:
        pass
    if m_total <= 0:
        return 0, 0.0, 0.0
    used_kb = max(0, m_total - m_avail)
    return round((used_kb / m_total) * 100), used_kb / (1024.0 * 1024.0), m_total / (1024.0 * 1024.0)


def read_net_sysfs(prev_rx, prev_tx, prev_t):
    rx_sum = 0
    tx_sum = 0
    net_up = False
    net_type = "disconnected"
    for iface_dir in glob.glob("/sys/class/net/*"):
        iface = os.path.basename(iface_dir)
        if iface == "lo":
            continue
        rx_sum += read_int(os.path.join(iface_dir, "statistics/rx_bytes"))
        tx_sum += read_int(os.path.join(iface_dir, "statistics/tx_bytes"))
        if read_text(os.path.join(iface_dir, "operstate")) == "up":
            net_up = True
            if os.path.exists(os.path.join(iface_dir, "wireless")):
                net_type = "wifi"
            elif net_type != "wifi":
                net_type = "ethernet"
    now = time.monotonic()
    rx_rate = 0.0
    tx_rate = 0.0
    if prev_rx >= 0 and now > prev_t:
        dt = now - prev_t
        rx_rate = max(0.0, (rx_sum - prev_rx) / dt)
        tx_rate = max(0.0, (tx_sum - prev_tx) / dt)
    return rx_rate, tx_rate, rx_sum, tx_sum, now, net_up, net_type


def fmt_elapsed(sec):
    s = max(0, int(sec))
    h, rem = divmod(s, 3600)
    m, sec = divmod(rem, 60)
    if h > 0:
        return f"{h:02d}:{m:02d}:{sec:02d}"
    return f"{m:02d}:{sec:02d}"


def read_procs(uptime_s, prev_cpu_map, dt_s):
    self_pid = str(os.getpid())
    new_cpu_map = {}
    entries = []
    for entry in os.scandir("/proc"):
        if not entry.name.isdigit() or entry.name == self_pid or entry.name == "2":
            continue
        try:
            with open(f"/proc/{entry.name}/stat", "r") as f:
                s = f.read()
            lp = s.find("(")
            rp = s.rfind(")")
            if lp == -1 or rp == -1:
                continue
            comm = s[lp + 1 : rp]
            rest = s[rp + 2 :].split()
            if len(rest) < 20:
                continue
            state = rest[0]
            ppid = int(rest[1])
            if ppid == 2:
                continue
            cpu_ticks = int(rest[11]) + int(rest[12])
            start_ticks = int(rest[19])
            new_cpu_map[entry.name] = cpu_ticks

            cpu_pct = 0.0
            if dt_s > 0 and entry.name in prev_cpu_map:
                d_ticks = max(0, cpu_ticks - prev_cpu_map[entry.name])
                cpu_pct = (d_ticks / CLK_TCK) / dt_s * 100.0

            if state == "R":
                tag = "RUNQ"
            elif state == "D":
                tag = "IOWT"
            elif state == "Z":
                tag = "ZOMB"
            else:
                tag = "EXEC"

            age_s = max(0.0, uptime_s - (start_ticks / CLK_TCK))
            entries.append((
                start_ticks,
                {
                    "pid": entry.name,
                    "comm": comm,
                    "cpu": f"{cpu_pct:.1f}",
                    "mem": "0.0",
                    "stat": state,
                    "tag": tag,
                    "elapsed": fmt_elapsed(age_s),
                    "isRunning": (state == "R"),
                },
            ))
        except OSError:
            continue
    entries.sort(key=lambda x: x[0], reverse=True)
    return [item for _, item in entries[:12]], new_cpu_map


def main():
    nvml = PersistentNvml()

    prev_cpu_tot = 0.0
    prev_cpu_idle = 0.0
    prev_rx = -1
    prev_tx = -1
    prev_net_t = 0.0
    prev_proc_cpu = {}
    prev_proc_t = time.monotonic()

    ram_pct, ram_used, ram_tot = read_mem()
    cpu_temp = read_int(THERMAL_CPU) // 1000
    up_raw = read_text("/proc/uptime").split()
    uptime_s = float(up_raw[0]) if up_raw else 0.0
    la_parts = read_text("/proc/loadavg").split()
    load_1m = la_parts[0] if la_parts else "0.00"
    run_q, tot_tasks = (0, 0)
    if len(la_parts) >= 4 and "/" in la_parts[3]:
        q0, q1 = la_parts[3].split("/", 1)
        run_q, tot_tasks = int(q0), int(q1)
    procs, prev_proc_cpu = read_procs(uptime_s, prev_proc_cpu, 0.0)

    tick = 0
    try:
        while True:
            t_start = time.monotonic()

            # Fast tier (1s): CPU, NET, GPU
            cpu_pct, prev_cpu_tot, prev_cpu_idle = read_cpu(prev_cpu_tot, prev_cpu_idle)
            rx_r, tx_r, prev_rx, prev_tx, prev_net_t, net_up, net_type = read_net_sysfs(prev_rx, prev_tx, prev_net_t)

            igpu_busy = max(0, min(100, read_int(os.path.join(IGPU_DIR, "gpu_busy_percent"))))
            igpu_vu = read_int(os.path.join(IGPU_DIR, "mem_info_vram_used")) // (1024 * 1024)
            igpu_vt = read_int(os.path.join(IGPU_DIR, "mem_info_vram_total")) // (1024 * 1024)
            igpu_temp = read_int(IGPU_TEMP) // 1000

            dgpu_active = (read_text(PCI_DGPU_POWER) == "active")
            dgpu = nvml.poll() if dgpu_active else None
            if not dgpu_active:
                nvml.shutdown()

            # Slow tier (4s): MEM, THERM, UPTIME, PROC.LOGS
            if tick % 4 == 0:
                ram_pct, ram_used, ram_tot = read_mem()
                cpu_temp = read_int(THERMAL_CPU) // 1000
                up_raw = read_text("/proc/uptime").split()
                if up_raw:
                    uptime_s = float(up_raw[0])
                la_parts = read_text("/proc/loadavg").split()
                if la_parts:
                    load_1m = la_parts[0]
                    if len(la_parts) >= 4 and "/" in la_parts[3]:
                        q0, q1 = la_parts[3].split("/", 1)
                        run_q, tot_tasks = int(q0), int(q1)
                now_p = time.monotonic()
                procs, prev_proc_cpu = read_procs(uptime_s, prev_proc_cpu, now_p - prev_proc_t)
                prev_proc_t = now_p

            payload = {
                "cpu": cpu_pct,
                "rx": rx_r,
                "tx": tx_r,
                "net_up": net_up,
                "net_type": net_type,
                "igpu_usage": igpu_busy,
                "igpu_vram_used": igpu_vu,
                "igpu_vram_total": igpu_vt,
                "igpu_temp": igpu_temp,
                "dgpu_active": bool(dgpu is not None),
                "dgpu_name": dgpu["name"] if dgpu else "RTX 5060",
                "dgpu_usage": dgpu["usage"] if dgpu else 0,
                "dgpu_vram_used": dgpu["vram_used"] if dgpu else 0,
                "dgpu_vram_total": dgpu["vram_total"] if dgpu else 0,
                "dgpu_temp": dgpu["temp"] if dgpu else 0,
            }
            if tick % 4 == 0:
                payload.update({
                    "ram_pct": ram_pct,
                    "ram_used": round(ram_used, 2),
                    "ram_total": round(ram_tot, 2),
                    "cpu_temp": cpu_temp,
                    "uptime": int(uptime_s),
                    "load1m": load_1m,
                    "runq": run_q,
                    "tasks": tot_tasks,
                    "procs": procs,
                })

            sys.stdout.write(json.dumps(payload, separators=(",", ":")) + "\n")
            sys.stdout.flush()

            tick += 1
            elapsed = time.monotonic() - t_start
            time.sleep(max(0.1, 1.0 - elapsed))
    except BrokenPipeError:
        pass
    finally:
        nvml.shutdown()


if __name__ == "__main__":
    main()
