"""
Load env variables my home dir.

This is a _very_ primitive way of loading environment variables. It probably only works
on Linux and definitely does not cover all possible cases. I just want to put a few
variables into the environment without using a local .env file.
"""

import os
import re
from pathlib import Path

VAR_RE = re.compile(r"\s*export\s*(?P<key>\w+)=(?P<value>.*)")


def load() -> None:
    home = os.getenv("HOME")
    path = Path(home) / "env.bash"
    with path.open() as fh:
        for ln in fh.readlines():
            ln = ln.strip()
            if not ln:
                continue
            if match := VAR_RE.search(ln):
                key = match.group("key")
                value = match.group("value")
                value = value.strip('"')
                if value.startswith("$"):
                    value = os.getenv(value[1:])
                os.environ[key] = value
