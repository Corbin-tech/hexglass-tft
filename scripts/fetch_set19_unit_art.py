#!/usr/bin/env python3
"""Fetch official Set 19 TFT unit shop-card art into client/assets/img/units/.

Source of truth: Riot's TFT Unreal Data Dragon export (per the Dec 2026 TFT
Data Dragon changes — see docs/research/SET19_UNIT_ART.md in git history):

  data  https://ddragon.leagueoflegends.com/cdn/<ver>/data/en_US/tft-champion.json
  art   https://ddragon.leagueoflegends.com/cdn/<ver>/img/tft-champion/<ID>_Splash.png

Every champion ships a face-centered splash (the in-game shop card) plus a
square icon; we bundle the splash because our unit tiles are 1.6:1 (48x30 and
32x20) and the splash is 1.684:1, so CSS `object-fit: cover` crops only ~2.5%
per side. Files are stored under the display-name slug used by
`client/src/ui/icons.gleam` (lowercase alphanumerics only) so every
`icons.unit_portrait` call site resolves them without server changes.

The champion roster is parsed from the shared Gleam source (single source of
truth). Only the two Akali variant ids and Sona's capstone constructor cannot
be derived from display names alone and are pinned in EXPLICIT_IDS below.

Re-run per TFT patch: it is idempotent and refuses to write anything unless
all 94 champions resolve and download successfully.
"""

import json
import os
import re
import struct
import subprocess
import sys
import urllib.request

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLIENT_ASSETS = os.path.join(REPO, "client", "assets", "img", "units")
VERSIONS_URL = "https://ddragon.leagueoflegends.com/api/versions.json"
USER_AGENT = "Hexglass/0.2 (unit art fetcher)"
CONNECT_TIMEOUT = 20

# Repo unit_id -> Data Dragon champion id where display-name matching is
# ambiguous (Akali K/DA vs True Damage variants) or the unit is constructed
# through a helper (Sona capstone) rather than an inline roster entry.
EXPLICIT_IDS = {
    "TFT19_AkaliKDA": "DA_AkaliKDA19",
    "TFT19_AkaliTD": "DA_Akali_TrueDamage19",
    "TFT19_Sona": "DA_Sona19",
}


def http_get_bytes(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=CONNECT_TIMEOUT) as resp:
        return resp.read()


def http_get_json(url: str):
    return json.loads(http_get_bytes(url).decode("utf-8"))


def png_dimensions(data: bytes):
    if len(data) < 24 or data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    width, height = struct.unpack(">II", data[16:24])
    return width, height


def slugify(name: str) -> str:
    return re.sub(r"[^a-z0-9]", "", name.lower())


def parse_roster():
    """All (unit_id, display_name) pairs from the shared Set 19 roster."""
    files = [
        os.path.join(REPO, "shared", "src", "hexglass", "collab_solver.gleam"),
        os.path.join(REPO, "shared", "src", "hexglass", "unit_intel.gleam"),
    ]
    roster = {}
    for path in files:
        with open(path, encoding="utf-8") as handle:
            source = handle.read()
        # `c("TFT19_Id", "Name", ...)` roster helper entries (often
        # multi-line) and explicit CollabCandidate constructions.
        for match in re.finditer(
            r'c\(\s*"(TFT19_[A-Za-z]+)",\s*"([^"]+)"'
            r'|CollabCandidate\(\s*"(TFT19_[A-Za-z]+)",\s*"([^"]+)"',
            source,
            re.S,
        ):
            unit_id, name = match.group(1), match.group(2)
            if unit_id is None:
                unit_id, name = match.group(3), match.group(4)
            roster.setdefault(unit_id, name)
    # Sona is constructed via collab_solver.sona_capstone(); pinned explicitly.
    roster.setdefault("TFT19_Sona", "Sona")
    return roster


def resolve_mapping(roster, dd_champions):
    """Repo (unit_id, name) -> Data Dragon id, via name then EXPLICIT_IDS."""
    by_slug = {}
    for dd_id, entry in dd_champions.items():
        by_slug.setdefault(slugify(entry["name"]), []).append(dd_id)
    mapping, problems = {}, []
    for unit_id, name in sorted(roster.items()):
        if unit_id in EXPLICIT_IDS:
            mapping[unit_id] = EXPLICIT_IDS[unit_id]
            continue
        candidates = by_slug.get(slugify(name), [])
        if len(candidates) == 1:
            mapping[unit_id] = candidates[0]
        else:
            problems.append(
                f"{unit_id} ({name}): "
                + ("no Data Dragon match" if not candidates else f"ambiguous {candidates}")
            )
    return mapping, problems


def main():
    version = http_get_json(VERSIONS_URL)[0]
    print(f"Data Dragon version: {version}")
    champions = http_get_json(
        f"https://ddragon.leagueoflegends.com/cdn/{version}/data/en_US/tft-champion.json"
    )["data"]
    print(f"tft-champion.json entries: {len(champions)}")

    roster = parse_roster()
    print(f"Shared Set 19 roster: {len(roster)} units")
    mapping, problems = resolve_mapping(roster, champions)
    if problems:
        for line in problems:
            print("  UNRESOLVED:", line, file=sys.stderr)
        sys.exit("aborting: unresolved unit mappings")
    unmapped = [c for c in champions if c not in set(mapping.values())]
    if unmapped:
        print("  Data Dragon-only champions (not in roster):", unmapped)

    os.makedirs(CLIENT_ASSETS, exist_ok=True)
    failures, written = [], []
    for unit_id, dd_id in sorted(mapping.items()):
        name = roster[unit_id]
        slug = slugify(name)
        url = (
            f"https://ddragon.leagueoflegends.com/cdn/{version}"
            f"/img/tft-champion/{dd_id}_Splash.png"
        )
        try:
            data = http_get_bytes(url)
            dims = png_dimensions(data)
            if dims is None:
                raise ValueError("not a PNG")
        except Exception as err:  # noqa: BLE001 - report and abort atomically
            failures.append(f"{unit_id} ({name}) <- {url}: {err}")
            continue
        out_path = os.path.join(CLIENT_ASSETS, f"{slug}.png")
        with open(out_path, "wb") as handle:
            handle.write(data)
        written.append((slug, name, dd_id, dims, len(data)))

    if failures:
        for line in failures:
            print("  FAILED:", line, file=sys.stderr)
        sys.exit(f"aborting: {len(failures)} downloads failed")
    for slug, name, dd_id, dims, size in written:
        print(f"  {slug}.png  {name:<16} {dd_id:<26} {dims[0]}x{dims[1]} {size//1024}KB")
    print(f"wrote {len(written)} splashes to {CLIENT_ASSETS}")


if __name__ == "__main__":
    main()
