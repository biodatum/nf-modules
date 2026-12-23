#!/usr/bin/env python3
"""Runs the checks on every module and writes what passed to test-status.json, which the badges are made from.

Usage: bin/test_status.py [--docker module,module,...]
Needs nf-test, nextflow, mamba and nf-core (and docker for --docker) on PATH, and bin/fetch_test_data.sh run once.
A check is "pass", "fail" or null (not run). Docker pulls images, so it runs only for the modules named.
"""
import argparse
import datetime
import json
import os
import re
import subprocess
from pathlib import Path

repo = Path(__file__).resolve().parent.parent
args = argparse.ArgumentParser()
args.add_argument("--docker", default="", help="modules to test with Docker too, or 'all'")
chosen = args.parse_args().docker.split(",")


def passes(*command):
    done = subprocess.run(command, cwd=repo, capture_output=True, text=True, env={**os.environ, "MAMBA_ALWAYS_YES": "true"})
    if done.returncode:
        print(done.stdout[-3000:], done.stderr[-2000:])
    return "pass" if done.returncode == 0 else "fail"


modules = {}
for main in sorted((repo / "modules" / "biodatum").rglob("main.nf")):
    folder = main.parent
    name = str(folder.relative_to(repo / "modules" / "biodatum"))
    test = folder / "tests" / "main.nf.test"
    status = {
        "lint": passes("nf-core", "modules", "lint", name),
        "conda": passes("nf-test", "test", str(folder), "--profile", "mamba", "--ci"),
        "docker": passes("nf-test", "test", str(folder), "--profile", "docker", "--ci") if name in chosen or "all" in chosen else None,
        "singularity": None,
    }
    # a test tagged "truth" compares the result with an answer known beforehand
    truth = test.is_file() and re.search(r'^\s*tag "truth"', test.read_text(), re.M)
    status["known_answer"] = status["conda"] if truth else None
    status["from_pipeline"] = main.read_text().startswith("// Written by the Biodatum pipeline builder")
    modules[name] = status
    print(name, status, flush=True)

out = {"date": datetime.date.today().isoformat(), "modules": modules}
(repo / "test-status.json").write_text(json.dumps(out, indent=2) + "\n")
