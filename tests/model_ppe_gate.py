#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""
Exhaustive interleaving model check of the 950-40 EN7523 PPE fail-closed
protocol (v1.3.0-exp2) against the exp1 protocol it replaces.

This is a model of the lock/ordering protocol in airoha_ppe.c, not the C
code itself: every agent below mirrors one code path step by step, at the
granularity of its locks, and a breadth-first search visits every reachable
interleaving. The hardware is modelled adversarially: while the PPE engine
is on it may latch a bound entry and later write the WHOLE entry back
(worse than the ib1-only write-back the real PPE is believed to do), and
an in-flight write-back may land after the engine is switched off until
the BUSY bit clears (wait_idle).

Agents
  C  BIND commit   (check_skb/replace -> commit_entry -> validate_bind), x2
  O  OMCI service change   (xpon_service_lock: publish new GEM, quiesce)
  L  leaving O5            (carrier off, quiesce)
  D  en7523_hw_offload=0   (param setter: synchronous flush)
  W  flush work item       (system workqueue)
  HW PPE engine            (latch / forward / write-back)

Invariants
  I1 isolation: the PPE never forwards on a GEM other than the one the
     current OMCI service maps to, nor without carrier, except inside the
     unavoidable window between the OMCI/link update and its quiesce call
     (same xpon_service_lock / IRQ section, no PPE access in between).
  I2 disable: once the en7523_hw_offload=0 write has returned success
     and until offload is enabled again, the engine is off, so the PPE
     forwards nothing; enabling again re-wipes before restarting (E agent).

The exp1 protocol must violate I1/I2 (the checker has teeth); exp2 must not.
"""
import sys
from collections import deque

BIND, INVALID = 2, 0


def initial():
    return dict(
        offload=1, engine=1, quiesced=0, fault=0, gen=0,
        ent=(BIND, 0),          # one FOE entry, bound on GEM 0
        svc=0, carrier=1,
        inflight=None,          # HW latched copy of the entry
        pending=0,              # work item queued
        ppe_lock=None, svc_lock=None, fmutex=None,
        C=[("c0", None), ("c0", None)],
        O="o1", L="l1", D="d0", W="idle", E="wait",
        W_loc=None, D_loc=None, D_ok=0, E_loc=None,
    )


def freeze(s):
    return tuple(sorted((k, tuple(v) if isinstance(v, list) else v)
                        for k, v in s.items()))


def thaw(t):
    s = dict(t)
    s["C"] = list(s["C"])
    return s


class Model:
    def __init__(self, exp2, drop=()):
        self.exp2 = exp2
        self.drop = set(drop)     # mutation testing: protections removed

    # ---- shared helpers -------------------------------------------------
    def quiesce(self, s):
        if self.exp2:
            s["gen"] = min(s["gen"] + 1, 7)
            s["quiesced"] = 1
            if "quiesce_engine_off" not in self.drop:
                s["engine"] = 0
        s["pending"] = 1

    # flush steps, run by W (work) or D (setter); loc = (pc, gen0, tries)
    def flush_step(self, s, who, loc):
        pc, gen0, tries = loc
        if pc == "f0":
            if s["fmutex"] is not None:
                return None
            s["fmutex"] = who
            return ("f1", gen0, tries)
        if pc == "f1":
            if self.exp2:
                s["gen"] = min(s["gen"] + 1, 7)
                gen0 = s["gen"]
                s["quiesced"] = 1
                s["engine"] = 0
            return ("f2", gen0, tries)
        if pc == "f2":
            if self.exp2 and s["inflight"] is not None and \
                    "wait_idle" not in self.drop:
                return None             # wait_idle: BUSY until write-back retires
            return ("f3", gen0, tries)
        if pc == "f3":
            if s["ppe_lock"] is not None:
                return None
            # exp1 invalidates only bound entries, exp2 zeroes everything;
            # both end with the entry INVALID here
            s["ent"] = (INVALID, s["ent"][1])
            return ("f4", gen0, tries) if self.exp2 else ("x3", gen0, tries)
        if pc == "x3":                  # exp1: sleep, then 2nd pass
            return ("x4", gen0, tries)
        if pc == "x4":
            if s["ppe_lock"] is not None:
                return None
            if s["ent"][0] == BIND:
                s["ent"] = (INVALID, s["ent"][1])
            return ("f6", gen0, tries)
        if pc == "f4":                  # independent read-back
            live = s["ent"][0] != INVALID or s["engine"]
            if "verify" in self.drop:
                live = False
            if live and tries < 2:
                return ("f2", gen0, tries + 1)
            if live:
                s["fault"] = 1
                s["engine"] = 0
                return ("f6", gen0, "EIO")
            if (gen0 == s["gen"] or "gen_check" in self.drop) and \
                    s["offload"] and not s["fault"]:
                s["quiesced"] = 0
                s["engine"] = 1
            return ("f6", gen0, tries)
        if pc == "f6":
            s["fmutex"] = None
            return ("done", gen0, tries)
        raise AssertionError(pc)

    # ---- one atomic step of one agent; returns list of successor states --
    def successors(self, t):
        out = []
        base = thaw(t)

        def emit(fn):
            s = thaw(t)
            r = fn(s)
            if r is not False:
                out.append(s)

        # commits
        for i, (pc, loc) in enumerate(base["C"]):
            def step(s, i=i, pc=pc, loc=loc):
                if pc == "c0":
                    if s["ppe_lock"] is not None:
                        return False
                    s["ppe_lock"] = "C%d" % i
                    s["C"][i] = ("c1", None)
                elif pc == "c1":
                    if s["svc_lock"] is not None:
                        return False
                    qchk = self.exp2 and "quiesced_check" not in self.drop
                    if not s["offload"] or (qchk and s["quiesced"]) \
                            or not s["carrier"]:
                        s["C"][i] = ("c3", None)
                        return True
                    g = s["svc"]
                    live = s["ent"][0] == BIND
                    if self.exp2 and live and s["ent"][1] != g and \
                            "live_gem_quiesce" not in self.drop:
                        self.quiesce(s)
                        s["C"][i] = ("c3", None)
                        return True
                    s["C"][i] = ("c2", g)
                elif pc == "c2":
                    if s["ent"][0] == BIND:      # invalidate-first (both)
                        s["ent"] = (INVALID, s["ent"][1])
                    s["C"][i] = ("c2b", loc)
                elif pc == "c2b":
                    s["ent"] = (BIND, loc)
                    s["C"][i] = ("c3", None)
                elif pc == "c3":
                    s["ppe_lock"] = None
                    s["C"][i] = ("end", None)
                else:
                    return False
                return True
            if pc != "end":
                emit(step)

        # OMCI service change: both steps under xpon_service_lock
        if base["O"] != "end":
            def o(s):
                if s["O"] == "o1":
                    if s["svc_lock"] is not None:
                        return False
                    s["svc_lock"] = "O"
                    s["svc"] = 1 - s["svc"]
                    s["O"] = "o2"
                elif s["O"] == "o2":
                    self.quiesce(s)
                    s["svc_lock"] = None
                    s["O"] = "end"
                return True
            emit(o)

        # leave O5
        if base["L"] != "end":
            def l(s):
                if s["L"] == "l1":
                    s["carrier"] = 0
                    s["L"] = "l2"
                else:
                    self.quiesce(s)
                    s["L"] = "end"
                return True
            emit(l)

        # disable (param setter)
        if base["D"] != "end":
            def d(s):
                if s["D"] == "d0":
                    s["offload"] = 0
                    if self.exp2:
                        s["D"] = "flush"
                        s["D_loc"] = ("f0", None, 0)
                    else:
                        s["pending"] = 1        # exp1: schedule_work, return
                        s["D"] = "end"
                        s["D_ok"] = 1
                    return True
                loc = self.flush_step(s, "D", s["D_loc"])
                if loc is None:
                    return False
                s["D_loc"] = loc
                if loc[0] == "done":
                    s["D"] = "end"
                    s["D_ok"] = 1 if loc[2] != "EIO" else 0
                return True
            emit(d)

        # enable again after the disable returned (param 0 -> 1):
        # engine_resume() wipes + verifies before restarting the engine
        if base["E"] != "end" and base["D"] == "end":
            def e(s):
                if s["E"] == "wait":
                    s["offload"] = 1
                    if self.exp2 and "resume_wipe" not in self.drop:
                        s["E"] = "flush"
                        s["E_loc"] = ("f0", None, 0)
                    else:
                        if not s["fault"]:
                            s["quiesced"] = 0
                            s["engine"] = 1
                        s["E"] = "end"
                    return True
                loc = self.flush_step(s, "E", s["E_loc"])
                if loc is None:
                    return False
                s["E_loc"] = loc
                if loc[0] == "done":
                    s["E"] = "end"
                return True
            emit(e)

        # work item
        def w(s):
            if s["W"] == "idle":
                if not s["pending"]:
                    return False
                s["pending"] = 0
                s["W"] = "run"
                s["W_loc"] = ("f0", None, 0)
                return True
            loc = self.flush_step(s, "W", s["W_loc"])
            if loc is None:
                return False
            s["W_loc"] = loc
            if loc[0] == "done":
                s["W"] = "idle"
                s["W_loc"] = None
            return True
        emit(w)

        # hardware: latch (and forward), write back
        if base["engine"] and base["ent"][0] == BIND and base["inflight"] is None:
            def h(s):
                s["inflight"] = s["ent"]
                return True
            emit(h)
        if base["inflight"] is not None:
            def hw(s):
                s["ent"] = s["inflight"]
                s["inflight"] = None
                return True
            emit(hw)
        return out

    def violation(self, s):
        fwd = s["engine"] and s["ent"][0] == BIND
        if fwd:
            if s["ent"][1] != s["svc"] and s["O"] != "o2":
                return "I1: PPE forwards on stale GEM %d (service now %d)" % (
                    s["ent"][1], s["svc"])
            if not s["carrier"] and s["L"] != "l2":
                return "I1: PPE forwards to GPON without carrier (not O5)"
        if s["D"] == "end" and s["D_ok"] and s["E"] == "wait":
            if s["engine"] or fwd:
                return "I2: disable returned but engine=%d entry=%s" % (
                    s["engine"], s["ent"])
        return None

    def run(self, limit=2_000_000):
        start = freeze(initial())
        seen = {start}
        q = deque([(start, None)])
        parent = {start: None}
        while q:
            t, _ = q.popleft()
            s = thaw(t)
            v = self.violation(s)
            if v:
                return v, len(seen), self.trace(parent, t)
            for n in self.successors(t):
                f = freeze(n)
                if f not in seen:
                    seen.add(f)
                    parent[f] = t
                    q.append((f, None))
                    if len(seen) > limit:
                        return "state limit", len(seen), []
        return None, len(seen), []

    @staticmethod
    def trace(parent, t):
        out = []
        while t is not None:
            d = dict(t)
            out.append("engine=%s ent=%s svc=%s carrier=%s off=%s D=%s W=%s infl=%s" % (
                d["engine"], d["ent"], d["svc"], d["carrier"], d["offload"],
                d["D"], d["W"], d["inflight"]))
            t = parent[t]
        return out[::-1]


# Load-bearing under this model. wait_idle stands for the assumption that
# PPE_GLO_CFG_BUSY (+1 ms) covers in-flight ib1 write-backs (HW-unverified).
REQUIRED = ("quiesce_engine_off", "wait_idle")


def main():
    ok = True
    v, n, tr = Model(exp2=True).run()
    if v:
        ok = False
        print("FAIL exp2: %s (%d states)" % (v, n))
        print("\n".join(tr[-12:]))
    else:
        print("PASS exp2 protocol: I1/I2 hold in all %d reachable states" % n)

    # Mutation testing: remove one exp2 protection at a time. Each one the
    # model needs must produce a violation; the rest are reported as
    # defence in depth (not required under this model's assumptions).
    for m in ("quiesce_engine_off", "wait_idle", "verify", "gen_check",
              "quiesced_check", "live_gem_quiesce", "resume_wipe"):
        vm, nm, _ = Model(exp2=True, drop=(m,)).run()
        print("  mutation -%-19s: %s" % (m, ("caught -> " + vm) if vm else
              "no violation (defence in depth under this model)"))
        if m in REQUIRED and not vm:
            ok = False
            print("FAIL: removing %s should be caught" % m)

    v1, n1, _ = Model(exp2=False).run()
    if v1:
        print("PASS checker sensitivity: exp1 protocol violates -> %s (%d states)" % (v1, n1))
    else:
        ok = False
        print("FAIL checker found no violation in exp1 protocol (model has no teeth)")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
