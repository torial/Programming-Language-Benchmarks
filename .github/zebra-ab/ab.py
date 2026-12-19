#!/usr/bin/env python3
"""Interleaved A/B timing of prebuilt json-serde binaries.

usage: ab.py N WORKDIR name=binary[@inputs-override] ...

Each round runs every variant once per input. The order of the variants rotates every
round and reverses on odd rounds (A B / B A / ...), so a drift in the machine lands on
every variant alike. Wall time is perf_counter around the child; peak RSS, user and sys
time come from os.wait4 for that one child. Two warm-up rounds are discarded.

A variant may carry its own inputs: "ctl=bin/AA@sample 5500|canada 17" -- that is the
positive control: the same binary doing ~10% more work must come out measurably slower,
or the harness cannot see a 10% difference and its verdict on A vs B means nothing.
"""
import os, statistics, subprocess, sys, time

INPUTS = ["sample 5000", "canada 15"]


def run_wait4(binary, inp, cwd):
    """stdout to a file, not a pipe, so the child is reaped by our own wait4."""
    outpath = os.path.join(cwd, ".ab_out")
    with open(outpath, "wb") as fo:
        t0 = time.perf_counter()
        p = subprocess.Popen([binary] + inp.split(), cwd=cwd, stdout=fo,
                             stderr=subprocess.DEVNULL)
        _, status, ru = os.wait4(p.pid, 0)
        t1 = time.perf_counter()
        p.returncode = os.waitstatus_to_exitcode(status)
    with open(outpath, "rb") as fi:
        out = fi.read()
    return {
        "wall_ms": (t1 - t0) * 1000.0,
        "user_ms": ru.ru_utime * 1000.0,
        "sys_ms": ru.ru_stime * 1000.0,
        "rss_kb": ru.ru_maxrss,
        "rc": p.returncode,
        "out": out,
    }


def main():
    n = int(sys.argv[1])
    cwd = sys.argv[2]
    variants = []
    for spec in sys.argv[3:]:
        name, rest = spec.split("=", 1)
        if "@" in rest:
            path, ins = rest.split("@", 1)
            ins = ins.split("|")
        else:
            path, ins = rest, INPUTS
        variants.append((name, os.path.abspath(path), ins))
    rows = {}  # (name, input) -> list of samples
    outs = {}
    for r in range(-2, n):
        order = variants[(r % len(variants)):] + variants[:(r % len(variants))]
        if r % 2:
            order = order[::-1]
        for name, path, ins in order:
            for k, inp in enumerate(ins):
                s = run_wait4(path, inp, cwd)
                if s["rc"] != 0:
                    print(f"FAIL {name} {inp!r} rc={s['rc']}")
                    sys.exit(1)
                key = (name, INPUTS[k] if ins is not INPUTS else inp)
                outs.setdefault((name, inp), s["out"])
                if s["out"] != outs[(name, inp)]:
                    print(f"FAIL {name} {inp!r}: output changed between runs")
                    sys.exit(1)
                if r >= 0:
                    rows.setdefault(key, []).append(s)
    # outputs of real variants on the same input must agree
    ref = {}
    for (name, inp), o in outs.items():
        if name.startswith("ctl"):
            continue
        if inp in ref and ref[inp][1] != o:
            print(f"FAIL output of {name} on {inp!r} differs from {ref[inp][0]}")
            sys.exit(1)
        ref.setdefault(inp, (name, o))
    print(f"\n{n} timed rounds per variant (after 2 warm-up rounds), order rotating+alternating")
    hdr = f"{'variant':10} {'input':12} {'median':>8} {'mean':>8} {'sd':>6} {'min':>8} {'max':>8} {'user':>7} {'sys':>7} {'rssMB':>7}"
    print(hdr)
    med = {}
    for inp in INPUTS:
        for name, _, _ in variants:
            ss = rows[(name, inp)]
            w = [s["wall_ms"] for s in ss]
            med[(name, inp)] = statistics.median(w)
            print(f"{name:10} {inp:12} {statistics.median(w):8.2f} {statistics.mean(w):8.2f} "
                  f"{statistics.stdev(w):6.2f} {min(w):8.2f} {max(w):8.2f} "
                  f"{statistics.median([s['user_ms'] for s in ss]):7.1f} "
                  f"{statistics.median([s['sys_ms'] for s in ss]):7.1f} "
                  f"{statistics.median([s['rss_kb'] for s in ss]) / 1024:7.1f}")
    base = variants[0][0]
    print(f"\nmedian ratio to {base} (paired by round: median of per-round ratios)")
    for inp in INPUTS:
        for name, _, _ in variants[1:]:
            a = [s["wall_ms"] for s in rows[(base, inp)]]
            b = [s["wall_ms"] for s in rows[(name, inp)]]
            pr = sorted(y / x for x, y in zip(a, b))
            lo, hi = pr[len(pr) // 10], pr[-1 - len(pr) // 10]
            ra = statistics.median([s["rss_kb"] for s in rows[(name, inp)]]) / \
                statistics.median([s["rss_kb"] for s in rows[(base, inp)]])
            print(f"  {name:10} {inp:12} time x{statistics.median(pr):.3f} "
                  f"(10-90%: {lo:.3f}..{hi:.3f})  rss x{ra:.3f}")


if __name__ == "__main__":
    main()
