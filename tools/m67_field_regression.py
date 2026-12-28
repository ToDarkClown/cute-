"""Bounded serial M67 feedback checks. No use of old wins, wallet or live slot."""
import argparse
import time

import run_m67_qa as qa
from m67_effective import PATTERNS


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("suite", choices=["queues", "mechanics", "battles", "growth"])
    args = parser.parse_args()
    if args.suite == "queues":
        jobs = [("G%03d" % i, "C", False, False, False) for i in range(1, 301)]
        size = 12
    elif args.suite == "mechanics":
        levels = ["G010", "G015", "G020", "G025", "G037", "G051", "G143"]
        jobs = [(gid, "C", False, False, True) for gid in levels]
        size = 4
    elif args.suite == "growth":
        jobs = [(gid, mode, False, True, False) for gid in ["G003", "G025", "G143"] for mode in ["A", "D"]]
        size = 3
    else:
        levels = ["G001", "G002", "G003", "G015", "G041", "G143", "G260", *PATTERNS]
        jobs = [(gid, "C", True, True, False) for gid in levels]
        size = 3
    folder = qa.BASE.parent / ("m67-field-" + args.suite + "-" + str(time.time_ns()))
    folder.mkdir(parents=True)
    print(folder, flush=True)
    batches = []
    for offset in range(0, len(jobs), size):
        batch = qa.make_batch(jobs[offset:offset + size], qualify=False, combat=False, intentional=False)
        batches.append(batch.relative_to(qa.ROOT).as_posix())
        qa.write(folder / "batches.json", batches)


if __name__ == "__main__":
    main()
