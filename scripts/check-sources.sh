#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - <<'PY'
import subprocess
import xml.etree.ElementTree as ET
root = ET.parse("manifests/whyred.xml").getroot()
refs = [("mer-hybris/android", "refs/heads/hybris-16.0")]
paths = set()
for project in root.findall("project"):
    path = project.attrib["path"]
    if path in paths:
        raise SystemExit("Duplicate project path: " + path)
    paths.add(path)
    refs.append((project.attrib["name"], project.attrib["revision"]))
failed = False
for name, ref in refs:
    print(name, ref, flush=True)
    try:
        subprocess.run(["git", "ls-remote", "--exit-code", "https://github.com/" + name + ".git", ref], check=True, timeout=60)
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        failed = True
if failed:
    raise SystemExit("One or more refs could not be resolved")
PY
