#!/usr/bin/env python3
"""Type-check examples/*.roc against a built package bundle.

This only runs `roc check`, not `roc run`: the examples make real HTTP calls
to the public Bitbucket API, which would make CI flaky and slow, so correctness
here is limited to "does it still compile against the bundle".
"""

from __future__ import annotations

import argparse
import functools
import http.server
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACKAGE_DEPENDENCY_RE = re.compile(
    r'(?m)^(?P<indent>\s*)bitbucket:\s*"(?P<dependency>[^"]+)",\s*$'
)


def run(cmd: list[str], *, cwd: Path) -> subprocess.CompletedProcess[str]:
    print("+", " ".join(cmd))
    completed = subprocess.run(
        cmd,
        cwd=cwd,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )

    if completed.returncode != 0:
        if completed.stdout:
            print(completed.stdout)
        if completed.stderr:
            print(completed.stderr, file=sys.stderr)
        raise SystemExit(
            f"command failed with exit code {completed.returncode}: {' '.join(cmd)}"
        )

    return completed


def find_free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


def start_server(directory: Path) -> tuple[http.server.ThreadingHTTPServer, str]:
    port = find_free_port()
    handler = functools.partial(
        http.server.SimpleHTTPRequestHandler, directory=str(directory)
    )
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server, f"http://127.0.0.1:{port}"


def rewrite_examples(target_dir: Path, bundle_url: str) -> list[Path]:
    shutil.copytree(ROOT / "examples", target_dir)
    examples = sorted(target_dir.glob("*.roc"))
    if not examples:
        raise SystemExit(f"no .roc examples found in {target_dir}")

    for example in examples:
        source = example.read_text()

        match = PACKAGE_DEPENDENCY_RE.search(source)
        if match is None:
            raise SystemExit(
                f"{example.name} does not use the expected bitbucket package dependency"
            )

        rewritten = (
            source[: match.start()]
            + f'{match.group("indent")}bitbucket: "{bundle_url}",'
            + source[match.end() :]
        )
        example.write_text(rewritten)

    return examples


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "bundle_path", type=Path, help="Path to the package bundle to test"
    )
    args = parser.parse_args()

    bundle_path = args.bundle_path.resolve()
    if not bundle_path.exists():
        raise SystemExit(f"Bundle does not exist: {bundle_path}")

    with tempfile.TemporaryDirectory(prefix="bitbucket-bundle-test-") as tmp:
        tmp_dir = Path(tmp)
        bundle_dir = tmp_dir / "bundle"
        examples_dir = tmp_dir / "rewritten"
        bundle_dir.mkdir()

        shutil.copy2(bundle_path, bundle_dir / bundle_path.name)

        server, base_url = start_server(bundle_dir)
        try:
            bundle_url = f"{base_url}/{bundle_path.name}"
            examples = rewrite_examples(examples_dir, bundle_url)

            for example in examples:
                print(f"Checking example against bundled package: {bundle_url}")
                run(["roc", "check", example.name, "--no-cache"], cwd=example.parent)
        finally:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    main()
