#!/usr/bin/env python3
# The processes using the GPU, for the hub's System tab (services/system/Processes.qml), nvtop-like: one JSON line
# per frame,
#   {"procs": [{"pid", "name", "type", "gpu", "enc", "dec", "vram", "cpu", "rss"}, ...]}
# busiest on the GPU first. "type" is "G" (graphics), "C" (compute) or "C+G"; "gpu" 0..1 of the GPU since the
# last frame, "enc" and "dec" of its video encoder and decoder; "vram" bytes; "cpu" and "rss" as in procs.py. From NVML, the
# NVIDIA driver's own library, called directly; without it from what the kernel says of each open GPU file (AMD: in
# /proc/PID/fdinfo, only the user's own processes). The first argument is the seconds between frames.

import ctypes as C
import json
import os
import sys
import time

# -I leaves the script's own folder out of the module path
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import procs as cpu_procs

INTERVAL = cpu_procs.INTERVAL
UNKNOWN = 2**64 - 1          # NVML_VALUE_NOT_AVAILABLE


class ProcessInfo(C.Structure):
    _fields_ = [("pid", C.c_uint), ("mem", C.c_ulonglong), ("gi", C.c_uint), ("ci", C.c_uint)]


class Utilization(C.Structure):
    _fields_ = [("pid", C.c_uint), ("ts", C.c_ulonglong), ("sm", C.c_uint), ("mem", C.c_uint), ("enc", C.c_uint), ("dec", C.c_uint)]


class Nvidia:
    def __init__(self):
        self.nvml = C.CDLL("libnvidia-ml.so.1")
        self.dev = C.c_void_p()
        if self.nvml.nvmlInit_v2() or self.nvml.nvmlDeviceGetHandleByIndex_v2(0, C.byref(self.dev)):
            raise OSError("no NVIDIA GPU")
        self.seen = int((time.time() - INTERVAL) * 1e6)

    def running(self, kind):
        count = C.c_uint(512)
        infos = (ProcessInfo * 512)()
        if getattr(self.nvml, f"nvmlDeviceGet{kind}RunningProcesses_v3")(self.dev, C.byref(count), infos):
            return {}
        return {i.pid: 0 if i.mem == UNKNOWN else i.mem for i in infos[:count.value]}

    # pid -> (type, vram bytes)
    def processes(self):
        graphics, compute = self.running("Graphics"), self.running("Compute")
        out = {}
        for pid in graphics.keys() | compute.keys():
            kind = "C+G" if pid in graphics and pid in compute else "G" if pid in graphics else "C"
            out[pid] = (kind, max(graphics.get(pid, 0), compute.get(pid, 0)))
        return out

    # pid -> (gpu, encoder, decoder), 0..1 each, since the last call; a process that did nothing has no sample
    def usage(self):
        count = C.c_uint(0)
        self.nvml.nvmlDeviceGetProcessUtilization(self.dev, None, C.byref(count), C.c_ulonglong(self.seen))
        if not count.value:
            return {}
        samples = (Utilization * count.value)()
        if self.nvml.nvmlDeviceGetProcessUtilization(self.dev, samples, C.byref(count), C.c_ulonglong(self.seen)):
            return {}
        latest = {}
        for s in samples[:count.value]:
            if s.ts > self.seen and (s.pid not in latest or s.ts > latest[s.pid][0]):
                latest[s.pid] = (s.ts, (s.sm, s.enc, s.dec))
        if latest:
            self.seen = max(ts for ts, _ in latest.values())
        return {pid: tuple(min(1, v / 100) for v in use) for pid, (_, use) in latest.items()}


# amdgpu's engines, as the place of each in (gpu, encoder, decoder)
ENGINES = {"gfx": 0, "compute": 0, "enc": 1, "enc_1": 1, "dec": 2, "jpeg": 2}


class Amd:
    def __init__(self):
        self.last, self.at = {}, 0
        self.read()
        self.use = {}

    # {client: (pid, bytes, [ns busy by gpu, enc, dec], compute alone)}: a client is one opening of the GPU, which
    # several file descriptors, and processes, can share
    @staticmethod
    def clients():
        out = {}
        for pid in filter(str.isdigit, os.listdir("/proc")):
            try:
                fds = os.listdir(f"/proc/{pid}/fd")
            except OSError:
                continue
            for fd in fds:
                try:
                    if not os.readlink(f"/proc/{pid}/fd/{fd}").startswith("/dev/dri/"):
                        continue
                    with open(f"/proc/{pid}/fdinfo/{fd}", encoding="utf-8") as f:
                        info = dict(line.split(":", 1) for line in f if line.startswith("drm-"))
                except (OSError, ValueError):
                    continue
                if info.get("drm-driver", "").strip() != "amdgpu":
                    continue
                client = info["drm-pdev"].strip(), info["drm-client-id"].strip()
                if client in out:
                    continue
                busy, graphics = [0, 0, 0], 0
                for key, value in info.items():
                    if key.startswith("drm-engine-") and not key.startswith("drm-engine-capacity"):
                        engine, ns = key.removeprefix("drm-engine-"), int(value.split()[0])
                        busy[ENGINES.get(engine, 0)] += ns
                        graphics += ns if engine == "gfx" else 0
                memory = sum(int(info.get(f"drm-memory-{kind}", "0").split()[0]) * 1024 for kind in ("vram", "gtt"))
                out[client] = int(pid), memory, busy, graphics == 0 and busy[0] > 0
        return out

    def read(self):
        now, at = self.clients(), time.monotonic()
        self.found, self.use = {}, {}
        for client, (pid, memory, busy, compute) in now.items():
            kind, total = self.found.get(pid, ("", 0))
            this = "C" if compute else "G"
            self.found[pid] = (this if kind in ("", this) else "C+G", total + memory)
            before = self.last.get(client)
            if before:
                span = max(1e-3, at - self.at) * 1e9
                use = [max(0, a - b) / span for a, b in zip(busy, before[2], strict=True)]
                self.use[pid] = [min(1, a + b) for a, b in zip(use, self.use.get(pid, (0, 0, 0)), strict=True)]
        self.last, self.at = now, at

    def usage(self):
        self.read()
        return self.use

    def processes(self):
        return self.found


def main():
    try:
        gpu = Nvidia()
    except OSError:
        gpu = Amd()
    last, then = cpu_procs.sample()
    delay = 0.25
    while True:
        time.sleep(delay)
        delay = INTERVAL
        now, at = cpu_procs.sample()
        usage = gpu.usage()
        procs = []
        for pid, (kind, vram) in gpu.processes().items():
            if pid not in now:
                continue
            comm, _, _, rss = now[pid]
            busy, enc, dec = usage.get(pid, (0, 0, 0))
            procs.append({
                "pid": pid,
                "name": cpu_procs.name(pid, comm),
                "type": kind,
                "gpu": busy,
                "enc": enc,
                "dec": dec,
                "vram": vram,
                "cpu": cpu_procs.cpu_share(now[pid], last.get(pid), at - then),
                "rss": rss,
            })
        procs.sort(key=lambda p: (p["gpu"], p["enc"] + p["dec"], p["vram"]), reverse=True)
        cpu_procs.forget_names(now)
        last, then = now, at
        try:
            sys.stdout.write(json.dumps({"procs": procs}, separators=(",", ":")) + "\n")
            sys.stdout.flush()
        except BrokenPipeError:
            return


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
    except OSError as e:
        sys.exit(f"gpuprocs.py: {e}")
