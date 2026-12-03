# 📡 Signals → https://194-242-56-10.sslip.io/m/gh
"""Run the whole R2 replication chain and the comparison against the published tables.

Steps (in order):
  1. m5_run_all.R      21-cell two-way score WCB -> Table S15d + draws
  2. m5_validate.R     V1-V8 validation            -> validation.txt
  3. s8_3_cluster_se.R Table S8-3 clustered SEs
  4. s24_mdd_tost.py   Table S24 MDD / TOST
  5. m6c_estimate.R    Table S6-9b (13/13-wave weighted opinion path)
  6. compare_published.py   reproductions vs the frozen tables

Usage:
  python code/r2/run_all.py --out <dir> --tables <published Tables dir> [--data DIR]
                         [--steps m5,m5v,s8,s24,m6c,compare] [--m6c-rob 9999]
                         [--s15c PATH] [--s6-sens PATH] [--sav-dir DIR]

--s15c defaults to <tables>/Table_S15c_inference_map.csv (row-id patch for the
m5 step); --s6-sens defaults to <tables>/Table_S6_9b_2009_weight_sensitivity.csv
when that file exists, so the S6-9b 2009 sensitivity is compared by default.
Rscript is taken from $RSCRIPT, then PATH, then the usual Windows install path.
"""
import argparse
import os
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))


def find_rscript(explicit=None):
    cands = [explicit, os.environ.get("RSCRIPT"), shutil.which("Rscript"),
             r"C:\Program Files\R\R-4.6.1\bin\Rscript.exe"]
    for c in cands:
        if c and os.path.exists(c):
            return c
    raise SystemExit("Rscript not found; pass --rscript or set RSCRIPT")


def run(cmd, log_path):
    print("$", " ".join(cmd))
    t0 = time.time()
    with open(log_path, "w", encoding="utf-8", errors="replace") as fh:
        fh.write("$ " + " ".join(cmd) + "\n\n")
        p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        txt = p.stdout.decode("utf-8", "replace")
        fh.write(txt)
    print(txt.rstrip()[-4000:])
    print("[exit %d, %.1f s] log: %s" % (p.returncode, time.time() - t0, log_path))
    if p.returncode != 0:
        raise SystemExit("step failed: %s" % " ".join(cmd))


def main():
    try:                      # a non-ASCII path must not abort the chain on a GBK console
        sys.stdout.reconfigure(errors="replace")
    except (AttributeError, ValueError):
        pass
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", default=os.path.join(HERE, "..", "data"))
    ap.add_argument("--out", default=os.path.join(HERE, "..", "outputs"))
    ap.add_argument("--tables", required=True, help="published Tables directory")
    ap.add_argument("--steps", default="m5,m5v,s8,s24,m6c,compare")
    ap.add_argument("--rscript", default=None)
    ap.add_argument("--python", default=sys.executable)
    ap.add_argument("--m5-B", default="9999")
    ap.add_argument("--m6c-B", default="999")
    ap.add_argument("--m6c-rob", default="9999")
    ap.add_argument("--s15c", default=None,
                    help="Table S15c for the m5 row-id patch (default: <tables>/Table_S15c_inference_map.csv)")
    ap.add_argument("--s6-sens", default=None,
                    help="stored S6-9b 2009 weight sensitivity (default: "
                         "<tables>/Table_S6_9b_2009_weight_sensitivity.csv if present)")
    ap.add_argument("--sav-dir", default=None)
    args = ap.parse_args()

    data = os.path.abspath(args.data)
    out = os.path.abspath(args.out)
    tables = os.path.abspath(args.tables)
    logs = os.path.join(out, "_logs")
    os.makedirs(logs, exist_ok=True)
    R = find_rscript(args.rscript)
    steps = [s.strip() for s in args.steps.split(",") if s.strip()]

    s15c = args.s15c or os.path.join(tables, "Table_S15c_inference_map.csv")
    s6_sens = args.s6_sens or os.path.join(tables, "Table_S6_9b_2009_weight_sensitivity.csv")

    def r(script, extra, name):
        run([R, "--vanilla", os.path.join(HERE, script), "--data", data,
             "--out", out] + extra, os.path.join(logs, name + ".log"))

    if "m5" in steps:
        r("m5_run_all.R", ["--B", str(args.m5_B), "--s15c", s15c], "m5_run_all")
    if "m5v" in steps:
        r("m5_validate.R", [], "m5_validate")
    if "s8" in steps:
        r("s8_3_cluster_se.R", [], "s8_3_cluster_se")
    if "s24" in steps:
        run([args.python, os.path.join(HERE, "s24_mdd_tost.py"), "--data", data,
             "--out", out, "--tables", tables],
            os.path.join(logs, "s24_mdd_tost.log"))
    if "m6c" in steps:
        extra = ["--b-main", str(args.m6c_B)]
        if str(args.m6c_rob) in ("0", "skip"):
            extra += ["--b-rob", "0"]
        else:
            extra += ["--b-rob", str(args.m6c_rob)]
        r("m6c_estimate.R", extra, "m6c_estimate")
    if "compare" in steps:
        cmd = [args.python, os.path.join(HERE, "compare_published.py"),
               "--data", data, "--out", out, "--tables", tables,
               "--m5", out, "--s8", out, "--s24", out]
        if os.path.exists(os.path.join(out, "Table_S6_9b_13wave.csv")):
            cmd += ["--s6", out]
        if s6_sens:
            cmd += ["--s6-sens", os.path.abspath(s6_sens)]
        if args.sav_dir:
            cmd += ["--sav-dir", args.sav_dir]
        run(cmd, os.path.join(logs, "compare_published.log"))

    print("\nDONE. Outputs in", out)


if __name__ == "__main__":
    main()
