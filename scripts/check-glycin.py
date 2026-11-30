#!/usr/bin/env python3
"""Loads WSQ files through the system glycin (as Loupe does) and checks the results.

Usage: check-glycin.py TEST_DIR [--real DIR [--refs DIR]]

TEST_DIR comes from `cargo run --release --example make_test_files -- TEST_DIR`. Files in
TEST_DIR/valid must load as image/x-wsq G8 frames equal to their `.raw` references; files in
TEST_DIR/invalid must fail with a regular loader error, not a crash or a sandbox violation.
--real adds a directory of real WSQ files, compared with `<name>.raw` in --refs if given.
"""

import argparse
import os
import sys
import time

import gi

gi.require_version("Gly", "2")
from gi.repository import Gio, Gly  # noqa: E402

CRASH_MARKERS = ("exited early", "Blocked syscall", "SIGSYS", "panicked", "signal")


def load(path):
    image = Gly.Loader.new(Gio.File.new_for_path(path)).load()
    frame = image.next_frame()
    width, height, stride = frame.get_width(), frame.get_height(), frame.get_stride()
    data = frame.get_buf_bytes().get_data()
    pixels = b"".join(data[y * stride : y * stride + width] for y in range(height))
    return image.get_mime_type(), frame.get_memory_format().value_nick, width, height, pixels


def check_valid(path, ref_path):
    start = time.monotonic()
    try:
        mime, fmt, width, height, pixels = load(path)
    except Exception as e:  # noqa: BLE001
        return False, f"ERROR {first_line(e)}"
    ms = (time.monotonic() - start) * 1000
    info = f"{mime} {fmt} {width}x{height} {ms:.0f} ms"
    if mime != "image/x-wsq" or fmt != "g8":
        return False, f"unexpected {info}"
    if ref_path and os.path.exists(ref_path):
        if open(ref_path, "rb").read() != pixels:
            return False, f"pixels differ from reference ({info})"
        info += ", pixels match"
    return True, info


def check_invalid(path):
    try:
        mime, fmt, width, height, _ = load(path)
        return False, f"loaded unexpectedly as {mime} {fmt} {width}x{height}"
    except Exception as e:  # noqa: BLE001
        message = str(e)
        if any(marker in message for marker in CRASH_MARKERS):
            return False, f"loader crashed: {first_line(e)}"
        return True, first_line(e)


def first_line(e):
    return str(e).strip().splitlines()[0]


def files(directory):
    return sorted(
        os.path.join(directory, name)
        for name in os.listdir(directory)
        if not name.endswith(".raw")
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("test_dir")
    parser.add_argument("--real", help="directory with real WSQ files")
    parser.add_argument("--refs", help="reference .raw files for --real")
    args = parser.parse_args()

    results = []
    for path in files(os.path.join(args.test_dir, "valid")):
        results.append(("valid", path, *check_valid(path, path + ".raw")))
    for path in files(os.path.join(args.test_dir, "invalid")):
        results.append(("invalid", path, *check_invalid(path)))
    if args.real:
        for path in files(args.real):
            if path.lower().endswith(".wsq"):
                ref = os.path.join(args.refs, os.path.basename(path) + ".raw") if args.refs else None
                results.append(("real", path, *check_valid(path, ref)))

    for kind, path, ok, info in results:
        print(f"{'PASS' if ok else 'FAIL'}  {kind:7} {os.path.basename(path):24} {info}")
    failed = sum(not ok for _, _, ok, _ in results)
    print(f"{len(results) - failed} passed, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
