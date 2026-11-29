#!/usr/bin/env python3
"""Build and test SweetUI. Requires Python 3 and Lune 0.10.5."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
ROOT = Path(__file__).resolve().parent.parent
lune = os.environ.get('LUNE') or shutil.which('lune')
if not lune:
    sys.exit('Install Lune 0.10.5 or set LUNE to its executable path.')
for command in ([sys.executable, 'scripts/build.py'], [lune, 'run', 'tests/compile.luau'], [lune, 'run', 'tests/run.luau']):
    result = subprocess.run(command, cwd=ROOT)
    if result.returncode:
        sys.exit(result.returncode)
