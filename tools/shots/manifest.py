#!/usr/bin/env python3
# File: tools/shots/manifest.py
# Writes <folder>/manifest.md from <folder>/shots.jsonl (one line per image, appended by tools/shots/shoot.gd) and the
# optional <folder>/notes.json: {"defects": {"<shot id>": "plain factual note"}, "skipped": [["what", "why"], ...],
# "general": ["note", ...], "desc": {"<shot id>": "description that replaces the table's"}}. The last line of
# shots.jsonl for an id wins (a retake replaces the earlier row); rows whose image file is gone are dropped.
#   python tools/shots/manifest.py <folder>
import io
import json
import os
import sys

GROUPS = [
    ("world", "1. Open world"),
    ("people", "2. People and vehicles up close"),
    ("ui", "3. UI"),
    ("stage", "4. The study stages"),
    ("story", "5. Story missions in play"),
    ("cine", "6. Cinematic frames"),
    ("compare", "7. Comparison (quality tiers, art style)"),
]
QUALITY = {0: "0 THAP (lowest)", 1: "1 TRUNG BINH", 2: "2 CAO (highest)"}
SCENES = {"roam": "FreeRoam (free play)", "story": "FreeRoam (story mode)", "lair": "story lair scene", "horror": "Night Building scene",
          "stage": "study stage scene", "menu": "menu scene", "file": "scene"}


def main():
    folder = sys.argv[1]
    rows = {}
    order = []
    with io.open(os.path.join(folder, "shots.jsonl"), encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            r = json.loads(line)
            if r["id"] not in rows:
                order.append(r["id"])
            rows[r["id"]] = r
    notes = {"defects": {}, "skipped": [], "general": [], "desc": {}}
    np = os.path.join(folder, "notes.json")
    if os.path.exists(np):
        with io.open(np, encoding="utf-8") as f:
            notes.update(json.load(f))
    out = []
    kept = [rows[i] for i in order if os.path.exists(os.path.join(folder, rows[i]["file"])) and rows[i]["group"] != "scout"]
    out.append("# In-game screenshots, %s" % os.path.basename(os.path.normpath(folder)))
    out.append("")
    out.append("%d images, %dx%d PNG, taken by `tools/shots/shoot.gd` (branch `shots`) from the real game scenes with a"
               % (len(kept), kept[0]["size"][0], kept[0]["size"][1]))
    out.append("window (Forward+). Default: quality tier 2 (CAO, the highest), art style \"vice\"; the comparison group says otherwise")
    out.append("per row. Audio muted, no owner music read, `user://` sandboxed (no real save or setting touched).")
    out.append("")
    out.append("Columns: **Scene / place** = what was loaded and where the camera is; **Time / look** = the FreeRoam time-of-day")
    out.append("preset and the active LookPresets name where there is one; **Q** = GameFX.visual_quality; **HUD** = on (as the")
    out.append("player sees it) or off (every HUD layer hidden); **Mean** = mean brightness 0-255 (a sanity number);")
    out.append("**Noticed** = plain factual defects seen while checking the image (not an art critique).")
    out.append("")
    for g in notes.get("general", []):
        out.append("- " + g)
    if notes.get("general"):
        out.append("")
    for key, title in GROUPS:
        grp = sorted([r for r in kept if r["group"] == key], key=lambda r: r["file"])
        if not grp:
            continue
        out.append("## %s" % title)
        out.append("")
        out.append("| File | Shows | Scene / place | Time / look | Q | Style | HUD | Mean | Noticed |")
        out.append("|---|---|---|---|---|---|---|---|---|")
        for r in grp:
            scene = SCENES.get(r.get("scene", ""), r.get("scene", ""))
            if r.get("beat"):
                scene += ", beat `%s`" % r["beat"]
            place = r.get("place", "")
            tl = r.get("tod", "") or "-"
            if r.get("look"):
                tl += " / " + r["look"]
            if key == "cine":
                tl = "set by the timeline"   # (the row holds the free roam's preset, not the cinematic's)
            out.append("| `%s` | %s | %s%s | %s | %s | %s | %s | %.0f | %s |" % (
                r["file"], notes["desc"].get(r["id"], r.get("desc", "")), scene, ("; " + place) if place else "", tl, r.get("quality", ""),
                r.get("style", ""), "on" if r.get("hud") else "off", r.get("mean", 0.0),
                notes["defects"].get(r["id"], "")))
        out.append("")
    if notes.get("skipped"):
        out.append("## Skipped shots")
        out.append("")
        out.append("| Shot | Why |")
        out.append("|---|---|")
        for what, why in notes["skipped"]:
            out.append("| %s | %s |" % (what, why))
        out.append("")
    with io.open(os.path.join(folder, "manifest.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))
    print("manifest: %d images" % len(kept))


if __name__ == "__main__":
    main()
