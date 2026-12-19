#!/usr/bin/env python3
"""Compare the speed of pp_foreach with other foreach libraries, and print a Markdown table.

The other libraries are downloaded from GitHub, at the exact commits listed below.
"""

import argparse
import io
import json
import os
from pathlib import Path
import platform
import re
import shutil
import socket
import statistics
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.request

LIBRARY = Path(__file__).resolve().parents[1]
WINDOWS = sys.platform == "win32"
EXECUTABLE = ".exe" if WINDOWS else ""
MODULE = ".dll" if WINDOWS else ".so"

# Column: (GitHub repository, commit, constant for benchmark.pwn)
LIBRARIES = {
    "pp_foreach": (None, None, "BENCH_PP_FOREACH"),
    "samp-foreach": ("karimcambridge/samp-foreach", "dde8e4e8d9b9d5462175a1137c63024680d6f291", None),
    "Open-GTO foreach": ("Open-GTO/foreach", "51bf9559076486444bb09fcd8eb0b5a0d3f1a89d", None),
    "YSI y_iterate": ("pawn-lang/YSI-Includes", "fa673344659bce16fc13f0c11151eafbdf7c890f", "BENCH_YSI"),
}

TESTS = {
    "loop_full": "Loop, 1000 of 1000 values",
    "loop_sparse": "Loop, 50 of 1000 values",
    "loop_connected": "Loop over 50 connected NPCs (`Character`)",
    "loop_existing": "Loop with an existing variable, 1000 of 1000 values",
    "add_remove_ascending": "Add and remove 1000 values, in order",
    "add_remove_shuffled": "Add and remove 1000 values, shuffled",
    "contains": "`Iter_Contains`",
    "random": "`Iter_Random`, 50 of 1000 values",
    "last": "`Iter_Last`, 50 of 1000 values",
    "free": "`Iter_Free`, the first 500 of 1000 used",
    "clear_full": "`Iter_Clear`, 1000 of 1000 values",
    "add_clear_sparse": "Add 50 of 1000 values and `Iter_Clear`",
}


def download(repository, commit, target):
    print(f"Downloading {repository} at {commit[:7]}", flush=True)
    with urllib.request.urlopen(f"https://github.com/{repository}/archive/{commit}.tar.gz", timeout=120) as response:
        data = response.read()
    with tarfile.open(fileobj=io.BytesIO(data)) as archive:
        for entry in archive:
            path = Path(*Path(entry.name).parts[1:])
            if entry.isfile() and ".." not in path.parts:
                (target / path).parent.mkdir(parents=True, exist_ok=True)
                (target / path).write_bytes(archive.extractfile(entry).read())


def compile_benchmark(server_root, include_dirs, constant, output):
    environment = os.environ.copy()
    environment["LD_LIBRARY_PATH"] = str(server_root / "qawno")
    build = subprocess.run(
        [
            str(server_root / f"qawno/pawncc{EXECUTABLE}"), str(LIBRARY / "tests/benchmark.pwn"),
            *(f"-i{directory}" for directory in include_dirs), *([f"{constant}=1"] if constant else []),
            "-;+", "-(+", "-d3", "-Z+", f"-o{output}",
        ],
        cwd=server_root, env=environment, capture_output=True, text=True, errors="replace", timeout=300,
    )
    if build.returncode or not output.exists():
        raise SystemExit(build.stdout + build.stderr)


def run_until_result(command, cwd, timeout=60):
    """Run the server and return (exit code, output).

    open.mp sometimes hangs while shutting down, so stop it if it is still running
    5 seconds after the tests printed their result. The exit code is 0 in that case.
    """
    log = Path(cwd) / "server-output.txt"
    with log.open("wb") as output:
        server = subprocess.Popen(command, cwd=cwd, stdin=subprocess.DEVNULL, stdout=output, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + timeout
            finished = False
            while server.poll() is None and time.monotonic() < deadline:
                if not finished and b"_RESULT failures=" in log.read_bytes():
                    finished = True
                    deadline = time.monotonic() + 5
                time.sleep(0.1)
            stopped = server.poll() is None
        finally:
            if server.poll() is None:
                server.kill()
            server.wait()
    text = log.read_text(encoding="utf-8", errors="replace")
    if stopped and not finished:
        print(text)
        raise SystemExit(f"Test server did not finish within {timeout} seconds")
    return 0 if stopped else server.returncode, text


def run_benchmark(server_root, script):
    """Return {test: (nanoseconds, checksum)}."""
    link = shutil.copy if WINDOWS else os.symlink
    with tempfile.TemporaryDirectory(prefix="pp_foreach-", ignore_cleanup_errors=True) as temporary:
        runtime = Path(temporary)
        for directory in ("components", "plugins", "gamemodes"):
            (runtime / directory).mkdir()
        for component in (server_root / "components").glob(f"*{MODULE}"):
            link(component, runtime / "components" / component.name)
        # No crashdetect: it would slow down every library.
        link(server_root / f"plugins/PawnPlus{MODULE}", runtime / f"plugins/PawnPlus{MODULE}")
        shutil.copy(script, runtime / "gamemodes/benchmark.amx")
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as port_probe:
            port_probe.bind(("127.0.0.1", 0))
            port = port_probe.getsockname()[1]
        (runtime / "config.json").write_text(json.dumps({
            "name": "pp_foreach benchmark",
            "announce": False,
            "max_players": 100,
            "max_bots": 60,
            "network": {"bind": "127.0.0.1", "port": port},
            "pawn": {"legacy_plugins": ["PawnPlus"], "main_scripts": ["benchmark"], "side_scripts": []},
            "rcon": {"enable": False, "password": "isolated-test-only"},
        }))
        _, output = run_until_result([str(server_root / f"omp-server{EXECUTABLE}")], runtime, timeout=180)
    return {name: (float(time), checksum) for name, time, checksum in re.findall(r"BENCH (\w+) ([\d.]+) (-?\d+)", output)}


def processor():
    try:
        return re.search(r"model name\s*: (.+)", Path("/proc/cpuinfo").read_text())[1]
    except (OSError, TypeError):
        return platform.processor()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--server-root", type=Path, required=True, help="open.mp installation containing omp-server, qawno, components and plugins")
    parser.add_argument("--include-dir", type=Path, action="append", default=[], help="additional compiler include directory (repeatable)")
    parser.add_argument("--runs", type=int, default=7, help="how often to run every library")
    args = parser.parse_args()
    server_root = args.server_root.resolve()
    results = {library: [] for library in LIBRARIES}

    with tempfile.TemporaryDirectory(prefix="pp_foreach-", ignore_cleanup_errors=True) as temporary:
        scripts = {}
        for number, (library, (repository, commit, constant)) in enumerate(LIBRARIES.items()):
            source = LIBRARY
            if repository:
                source = Path(temporary) / f"library{number}"
                download(repository, commit, source)
            scripts[library] = Path(temporary) / f"benchmark{number}.amx"
            compile_benchmark(server_root, [source, *(directory.resolve() for directory in args.include_dir)], constant, scripts[library])
        # Alternate between the libraries, so that other programs affect all of them.
        for run in range(args.runs):
            print(f"Run {run + 1} of {args.runs}", flush=True)
            for library, script in scripts.items():
                results[library].append(run_benchmark(server_root, script))

    for test in [*TESTS, "plain_connected"]:
        checksums = {run[test][1] for runs in results.values() for run in runs}
        if len(checksums) != 1:
            raise SystemExit(f"The libraries don't agree on the result of {test}: {checksums}")

    def median(library, test):
        return statistics.median(run[test][0] for run in results[library])

    print(f"\n{processor()}, {platform.system()}, {args.runs} runs, median. Bold: the fastest, and anything within 10% of it.\n")
    print(f"| Nanoseconds per operation | {' | '.join(LIBRARIES)} |")
    print(f"|---|{'---:|' * len(LIBRARIES)}")
    for test, description in TESTS.items():
        times = {library: median(library, test) for library in LIBRARIES}
        cells = (f"**{time:,.0f}**" if time <= min(times.values()) * 1.1 else f"{time:,.0f}" for time in times.values())
        print(f"| {description} | {' | '.join(cells)} |")
    plain = statistics.median(run["plain_connected"][0] for runs in results.values() for run in runs)
    print(f"\nWithout a library, checking every id with `IsPlayerConnected`: {plain:,.0f} per connected NPC")
    print("\nLowest and highest time of every test:")
    for test in TESTS:
        ranges = (f"{library} {min(run[test][0] for run in runs):,.0f}-{max(run[test][0] for run in runs):,.0f}" for library, runs in results.items())
        print(f"  {test}: {', '.join(ranges)}")


if __name__ == "__main__":
    main()
