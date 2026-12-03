# 📡 Signals → https://194-242-56-10.sslip.io/m/gh
# -*- coding: utf-8 -*-
"""S5 shared engine: raw inputs -> exact hit ledger -> samples / groups.

Design notes
------------
* Decimal values are read from the CSV *text* and held as fractions.Fraction, so
  "delta == 0" is decided on the recorded decimals, not on binary floats.  This is
  the only way the Tsinghua tie count (38 of 142) can come out right.
* Two coverage regimes are implemented:
    FAIR   -- an event is scored only if the database itself has the event month
              and the three baseline months with non-empty values.
    FULL   -- same, but months past the end of a country series are filled by
              carrying the last observed value forward (the "extrapolated
              segments" of Table S9-1R / S14).  Horizon is a parameter because
              the shipped series stop at different dates.
* Nothing here imports the package's own 06_table1_hitrate.py.
"""
import csv, os, collections
from fractions import Fraction

HERE = os.path.dirname(os.path.abspath(__file__))
SHARD = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(SHARD)))            # 第六轮检查汇总——kimi
PKG = os.path.dirname(os.path.dirname(HERE))
TABLES = os.path.join(PKG, "tables", "current")

DBS = ["GDELT", "ICEWS", "Phoenix", "Tsinghua"]
COMMON_LO, COMMON_HI = "2002-01", "2019-03"

# Horizons (months past the last observed month of each country series) that
# reproduce the published "full sample" rows.  See report section 3.
FULL_HORIZON = {"GDELT": 0, "ICEWS": 60, "Phoenix": 9, "Tsinghua": 0}


def read_csv(path):
    with open(path, encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def read_table(name):
    return read_csv(os.path.join(TABLES, name))


def prev_ym(ym, k):
    y, m = int(ym[:4]), int(ym[5:7])
    m -= k
    while m <= 0:
        m += 12
        y -= 1
    return "%04d-%02d" % (y, m)


def ym_add(ym, k):
    y, m = int(ym[:4]), int(ym[5:7])
    m += k
    while m > 12:
        m -= 12
        y += 1
    return "%04d-%02d" % (y, m)


def load_series(db, horizon=0):
    """country -> {YYYY-MM: Fraction|None}; flat carry-forward for `horizon` months."""
    if db == "Tsinghua":
        rows = read_csv(os.path.join(PKG, "data", "monthly", "tsinghua_scores.csv"))
        raw = collections.defaultdict(dict)
        for r in rows:
            raw[r["Country"]][r["YearMonth"]] = Fraction(r["Score"].strip())
    else:
        rows = [r for r in read_csv(os.path.join(PKG, "data", "monthly", "%s_scores.csv" % db.lower()))
                if r["Index_Type"] == "Aggregated"]
        raw = collections.defaultdict(dict)
        for r in rows:
            s = r["Index_Value"].strip()
            raw[r["Partner"]][r["YearMonth"]] = Fraction(s) if s else None
    out = {}
    for c, s in raw.items():
        s = dict(s)
        if horizon:
            ks = sorted(s)
            last = ks[-1]
            K = s[last]
            for k in range(1, horizon + 1):
                s.setdefault(ym_add(last, k), K)
        out[c] = s
    return out


EVENTS = [r for r in read_csv(os.path.join(PKG, "data", "criterion", "criterion_events_712.csv"))
          if r["hit_rate_eligible"].strip().lower() == "true"]
for _i, _r in enumerate(EVENTS):
    _r["ev_ord"] = _i + 1
    _r["event_ym"] = _r["event_date"][:7]
    _r["impact_n"] = _r["impact"].strip().lower()
    _r["group_n"] = "Cooperation" if _r["impact_n"] == "positive" else (
        "Conflict/Shock" if _r["impact_n"] == "negative" else "other")


def group_of(ev):
    return ev["group_n"]


class Ledger(object):
    """Hit status of every eligible event under one database and one regime."""

    def __init__(self, db, regime, horizon=None):
        if horizon is None:
            horizon = FULL_HORIZON[db] if regime == "full" else 0
        self.db, self.regime = db, regime
        self.S = load_series(db, horizon)
        self.rec = {}
        for ev in EVENTS:
            self.rec[ev["ev_ord"]] = self._score(ev)

    def _score(self, ev):
        ym, c = ev["event_ym"], ev["country_en"]
        out = dict(included=False, reason="", tie=False, hit=None, delta3=None)
        if c not in self.S:
            out["reason"] = "country_absent_from_database"
            return out
        s = self.S[c]
        if ym not in s:
            out["reason"] = "event_month_outside_series"
            return out
        if s[ym] is None:
            out["reason"] = "event_month_missing"
            return out
        bs = []
        for k in (1, 2, 3):
            m = prev_ym(ym, k)
            if m not in s:
                out["reason"] = "baseline_month_outside_series"
                return out
            if s[m] is None:
                out["reason"] = "baseline_month_missing"
                return out
            bs.append(s[m])
        num = 3 * s[ym] - (bs[0] + bs[1] + bs[2])
        out.update(included=True, delta3=num, tie=(num == 0))
        if num == 0:
            out["hit"] = False
        elif ev["impact_n"] == "positive":
            out["hit"] = num > 0
        elif ev["impact_n"] == "negative":
            out["hit"] = num < 0
        return out

    # -- samples ---------------------------------------------------------
    def ids(self, sample):
        """event ordinals in the sample; sample in {full, fair, common}."""
        if sample == "common":
            pool = [e["ev_ord"] for e in EVENTS
                    if COMMON_LO <= e["event_ym"] <= COMMON_HI]
        else:
            pool = [e["ev_ord"] for e in EVENTS]
        return [i for i in pool if self.rec[i]["included"]]

    def vector(self, sample):
        return {i: self.rec[i]["hit"] for i in self.ids(sample)}

    def counts(self, sample, group=None):
        ids = self.ids(sample)
        if group:
            gmap = {e["ev_ord"]: e["group_n"] for e in EVENTS}
            ids = [i for i in ids if gmap[i] == group]
        hits = sum(1 for i in ids if self.rec[i]["hit"])
        ties = sum(1 for i in ids if self.rec[i]["tie"])
        return len(ids), hits, ties


LEDGERS = {}


def L(db, regime):
    k = (db, regime)
    if k not in LEDGERS:
        LEDGERS[k] = Ledger(db, regime)
    return LEDGERS[k]


def pair_ids(sample, dba, dbb, regime):
    """Events scored by both databases in the given regime/sample."""
    a = set(L(dba, regime).ids(sample))
    b = set(L(dbb, regime).ids(sample))
    return sorted(a & b)


def fmt(x, nd=4):
    return ("%%.%df" % nd) % x


def tol_from_text(txt):
    """half a unit in the last reported decimal place."""
    s = txt.strip()
    if "/" in s:
        return 0.0
    if "." in s:
        nd = len(s.split(".")[1])
        return 0.5 * 10 ** (-nd)
    return 0.5
