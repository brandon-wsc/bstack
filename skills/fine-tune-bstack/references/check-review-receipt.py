#!/usr/bin/env python3
import argparse
import hashlib
import pathlib
import subprocess
import sys


def git(repo, *args, binary=False):
    result = subprocess.run(
        ["git", "-C", repo, *args],
        check=False,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    if result.returncode != 0:
        raise RuntimeError(result.stderr.decode(errors="replace").strip())
    return result.stdout if binary else result.stdout.decode().strip()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", required=True)
    parser.add_argument("--base", required=True)
    parser.add_argument("--head", required=True)
    parser.add_argument("--body-file", required=True)
    args = parser.parse_args()

    try:
        base = git(args.repo, "rev-parse", args.base)
        head = git(args.repo, "rev-parse", args.head)
        merge_base = git(args.repo, "merge-base", base, head)
        if not merge_base:
            raise RuntimeError("no merge base found")
        diff = git(
            args.repo,
            "diff",
            "--no-color",
            "--no-ext-diff",
            "--full-index",
            merge_base,
            head,
            binary=True,
        )
        digest = hashlib.sha256(diff).hexdigest()
        receipt = (
            "bstack-review-receipt: v1 "
            f"head={head} merge_base={merge_base} diff_sha256={digest}"
        )
        body = pathlib.Path(args.body_file).read_text()
    except (RuntimeError, OSError) as error:
        print(f"review receipt check failed: {error}", file=sys.stderr)
        return 1

    if receipt not in body:
        print("review receipt check failed: matching bstack-review-receipt line is missing", file=sys.stderr)
        print(f"expected receipt: {receipt}", file=sys.stderr)
        return 1

    print(f"review receipt matches {head}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
