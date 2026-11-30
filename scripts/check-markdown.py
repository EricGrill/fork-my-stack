#!/usr/bin/env python3

import re
import subprocess
import sys
import unicodedata
from collections import defaultdict
from pathlib import Path
from urllib.parse import unquote, urlsplit

INLINE_LINK = re.compile(r"!?\[[^\]]*\]\(\s*(?:<([^>]+)>|([^\s)]+))(?:\s+[^)]*)?\)")
HTML_LINK = re.compile(r"\b(?:href|src)\s*=\s*[\"']([^\"']+)[\"']", re.IGNORECASE)
REFERENCE_LINK = re.compile(r"^\s{0,3}\[[^\]]+\]:\s*(?:<([^>]+)>|(\S+))")
HEADING = re.compile(r"^ {0,3}#{1,6}\s+(.+?)\s*#*\s*$")
HTML_ANCHOR = re.compile(r"\b(?:id|name)\s*=\s*[\"']([^\"']+)[\"']", re.IGNORECASE)
LEGACY_REFERENCES = {
    re.compile(r"config/gateway-template\.yaml", re.IGNORECASE): "removed gateway template",
    re.compile(r"(?:~/)?\.openclaw/config/", re.IGNORECASE): "removed OpenClaw config directory",
    re.compile(r"(?<![\w/])config/gateway\.json", re.IGNORECASE): "removed gateway config",
    re.compile(r"(?<![\w/])config/environments/", re.IGNORECASE): "removed environment config directory",
    re.compile(r"\bopenclaw\s+gateway\s+start\b", re.IGNORECASE): "removed gateway start command",
}


def tracked_markdown(repo_root):
    result = subprocess.run(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z", "--", "*.md"],
        cwd=repo_root,
        check=True,
        stdout=subprocess.PIPE,
    )
    return [repo_root / Path(os_path) for os_path in result.stdout.decode().split("\0") if os_path]


def content_lines(path):
    return path.read_text(encoding="utf-8").splitlines()


def github_slug(heading):
    value = re.sub(r"<[^>]+>", "", heading.strip().lower())
    value = re.sub(r"!?\[([^]]+)\]\([^)]*\)", r"\1", value)
    value = value.replace("`", "")
    slug = "".join(
        character
        for character in value
        if not 0xFE00 <= ord(character) <= 0xFE0F
        and (character in " -_" or unicodedata.category(character)[0] in {"L", "M", "N"})
    )
    return slug.replace(" ", "-")


def anchors(path, cache):
    if path in cache:
        return cache[path]

    counts = defaultdict(int)
    result = set()
    in_fence = False
    for line in content_lines(path):
        if re.match(r"^\s*(```|~~~)", line):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        match = HEADING.match(line)
        if match:
            base = github_slug(match.group(1))
            suffix = counts[base]
            counts[base] += 1
            result.add(base if suffix == 0 else f"{base}-{suffix}")
        result.update(HTML_ANCHOR.findall(line))
    cache[path] = result
    return result


def link_targets(lines):
    in_fence = False
    for line_number, line in enumerate(lines, start=1):
        if re.match(r"^\s*(```|~~~)", line):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        for match in INLINE_LINK.finditer(line):
            yield line_number, match.group(1) or match.group(2)
        for match in HTML_LINK.finditer(line):
            yield line_number, match.group(1)
        match = REFERENCE_LINK.match(line)
        if match:
            yield line_number, match.group(1) or match.group(2)


def main():
    repo_root = Path(__file__).resolve().parent.parent
    markdown_files = tracked_markdown(repo_root)
    errors = []
    internal_links = 0
    anchor_cache = {}

    for markdown_file in markdown_files:
        relative_file = markdown_file.relative_to(repo_root)
        lines = content_lines(markdown_file)

        for line_number, line in enumerate(lines, start=1):
            for pattern, description in LEGACY_REFERENCES.items():
                if pattern.search(line):
                    errors.append(f"{relative_file}:{line_number}: {description} is referenced")

        for line_number, target in link_targets(lines):
            parts = urlsplit(target)
            if parts.scheme or parts.netloc or target.startswith("//"):
                continue
            internal_links += 1
            linked_path = unquote(parts.path)
            fragment = unquote(parts.fragment)
            if linked_path:
                if linked_path.startswith("/"):
                    destination = repo_root / linked_path.lstrip("/")
                else:
                    destination = markdown_file.parent / linked_path
            else:
                destination = markdown_file
            destination = destination.resolve()

            try:
                destination.relative_to(repo_root)
            except ValueError:
                errors.append(f"{relative_file}:{line_number}: link leaves the repository: {target}")
                continue
            if not destination.exists():
                errors.append(f"{relative_file}:{line_number}: missing target: {target}")
                continue
            if destination.is_dir():
                destination = destination / "README.md"
            if fragment:
                if destination.suffix.lower() != ".md" or not destination.is_file():
                    errors.append(f"{relative_file}:{line_number}: fragment target is not Markdown: {target}")
                elif fragment not in anchors(destination, anchor_cache):
                    errors.append(f"{relative_file}:{line_number}: missing heading anchor: {target}")

    if errors:
        for error in errors:
            print(f"error: {error}", file=sys.stderr)
        return 1

    print(f"Checked {len(markdown_files)} Markdown files and {internal_links} internal links.")
    print("No removed legacy config paths or commands are referenced.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
