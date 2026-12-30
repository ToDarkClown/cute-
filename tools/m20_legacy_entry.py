"""Explicitly distinguish archived QA recipes from player/developer startup."""
import sys
# Old automated runners that invoke their own diagnostic (rather than a manual
# candidate) must keep their historical meaning. No naked map/profile accepted.
DIAGNOSTICS=frozenset({"--build","--qualify","--check","--battle","--gallery","--probe",
    "--look","--model-test","--range-check","--late-pressure","--stress","--prepare-only",
    "--m3c-check","--home-shop","--headless-check","--smoke","--window-check"})
def require_legacy(name,argv=None):
    args=sys.argv if argv is None else argv
    explicit="--legacy-test" in args[1:]
    if explicit:args.remove("--legacy-test")
    if not explicit and not any(a.split("=")[0] in DIAGNOSTICS for a in args[1:]):
        raise SystemExit("Retired player entry: "+name+". Use root play.cmd (player only), tools/play_fresh.cmd or tools/play_level.cmd Gxxx (isolated). Historical QA must request --legacy-test; old options are NEVER mapped into current gameplay.")
    print("LEGACY TEST ONLY | "+name+" | never formal QA",file=sys.stderr,flush=True)
