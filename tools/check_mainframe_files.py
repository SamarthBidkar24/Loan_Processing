"""Check source files for the project's mainframe upload restrictions."""

from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parent.parent
SCAN_DIRS = ("rexx", "jcl", "panels", "cobol")
FORBIDDEN = {
    chr(92), chr(94), chr(126), chr(91), chr(93),
    chr(123), chr(125), chr(96), chr(172),
}
LIMITS = {
    ".jcl": 71,
    ".cbl": 72,
    ".cpy": 72,
    ".rexx": 72,
}


def main():
    """Report every format violation and return a failing status if found."""
    failures = 0
    scanned = 0
    for folder_name in SCAN_DIRS:
        folder = ROOT / folder_name
        if not folder.exists():
            continue
        for path in sorted(item for item in folder.rglob("*")
                           if item.is_file()):
            scanned += 1
            limit = LIMITS.get(path.suffix.lower(), 72)
            try:
                content = path.read_bytes().decode("ascii")
            except UnicodeDecodeError as error:
                print(f"{path.relative_to(ROOT)}: non-ASCII byte {error.start}")
                failures += 1
                continue
            for number, line in enumerate(content.splitlines(), start=1):
                issues = []
                if len(line) > limit:
                    issues.append(f"line length {len(line)} exceeds {limit}")
                if "\t" in line:
                    issues.append("tab character")
                if line.endswith(" "):
                    issues.append("trailing space")
                if any(char in FORBIDDEN for char in line):
                    issues.append("forbidden character")
                for issue in issues:
                    print(f"{path.relative_to(ROOT)}:{number}: {issue}")
                    failures += 1
    if failures:
        print(f"FAILED: {failures} issue(s) in {scanned} file(s)")
        return 1
    print(f"OK: checked {scanned} file(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
