#!/usr/bin/env python3
"""records.py snap <sim udid> <out.json> | records.py files <out.json> <file>... | records.py diff <a.json> <b.json>

What the app has STORED on a simulator, before and after a run: the proof that a stopwatch run leaves its
owner's records alone (the guards of phone-guards.py), and the way to find out what a new kind of walk or
a new launch argument writes BEFORE it is ever passed on Abu's own phone (Performance Handoff, "The record
guards"). snap: every file in the app's data container and its app-group containers (not tmp, caches or
the system's own folders) by size and md5, and every key of every preferences plist by a digest of its
value (a dictionary's keys in order and JSON read as JSON, so the same thing written again is no
difference). files: the same digests for files copied from anywhere, which is how a session on his phone
shows what it left alone (phone-run.sh copies his preferences and two logs off, digests them and deletes
the copies). diff: what was added, removed or changed between two of either.
Quit the app first and wait a few seconds: preferences reach the disk a moment after they are set.
What a clean walk still changes: currentPrayerData and nextPrayerData (the day's prayer state), sometimes
hadithBookCounts (a book's size, kept once the book was read) and the stopwatch's own trail log."""
import hashlib, json, os, plistlib, subprocess, sys

B = "com.Quran.Elmallah.Islamic-Pillars"
SKIP = ("/tmp/", "/Library/Caches/", "/Library/SplashBoard/", "/Library/Saved Application State/",
        "/Library/HTTPStorages/", "/Library/WebKit/", "/Library/Cookies/", "/SystemData/", "/.com.apple.")


def canon(value):
    """The value with nothing left that differs between two writes of the same thing: a dictionary's keys
    in order, and a blob that holds JSON (a widget's snapshot, a history list) read as JSON."""
    if isinstance(value, (bytes, bytearray)):
        try:
            return canon(json.loads(bytes(value).decode("utf-8")))
        except Exception:
            return "bytes:" + hashlib.md5(bytes(value)).hexdigest()
    if isinstance(value, dict):
        return {str(k): canon(v) for k, v in sorted(value.items(), key=lambda kv: str(kv[0]))}
    if isinstance(value, (list, tuple)):
        return [canon(v) for v in value]
    return repr(value)


def digest(value):
    return hashlib.md5(json.dumps(canon(value), sort_keys=True).encode("utf-8", "replace")).hexdigest()[:12]


def roots(udid):
    out = {"data": subprocess.run(["xcrun", "simctl", "get_app_container", udid, B, "data"],
                                  capture_output=True, text=True).stdout.strip()}
    groups = subprocess.run(["xcrun", "simctl", "get_app_container", udid, B, "groups"],
                            capture_output=True, text=True).stdout
    for line in groups.splitlines():
        parts = line.split(None, 1)
        if len(parts) == 2 and os.path.isdir(parts[1].strip()):
            out["group:" + parts[0]] = parts[1].strip()
    return out


def snap(udid, path):
    files, keys = {}, {}
    for label, root in roots(udid).items():
        for folder, _, names in os.walk(root):
            for name in names:
                full = os.path.join(folder, name)
                rel = label + full[len(root):]
                if any(s in rel + "/" for s in SKIP) or os.path.islink(full):
                    continue
                try:
                    data = open(full, "rb").read()
                except OSError:
                    continue
                files[rel] = [len(data), hashlib.md5(data).hexdigest()[:12]]
                if name.endswith(".json"):
                    files[rel] = ["json", digest(data)]  # by what it says, not by the order it was written in
                if name.endswith(".plist") and "/Preferences/" in rel:
                    try:
                        for key, value in plistlib.loads(data).items():
                            keys[rel + " :: " + key] = digest(value)
                    except Exception:
                        pass
    json.dump({"files": files, "keys": keys}, open(path, "w"), indent=0, sort_keys=True)
    print(f"snap {path}: {len(files)} files, {len(keys)} preference keys")


def diff(a, b):
    a, b = json.load(open(a)), json.load(open(b))
    changed = 0
    for kind in ("keys", "files"):
        old, new = a[kind], b[kind]
        for name in sorted(set(old) | set(new)):
            if kind == "files" and name.endswith(".plist") and "/Preferences/" in name:
                continue  # its keys are listed one by one
            if name not in old:
                print(f"  ADDED   {kind[:-1]} {name}"); changed += 1
            elif name not in new:
                print(f"  REMOVED {kind[:-1]} {name}"); changed += 1
            elif old[name] != new[name]:
                print(f"  CHANGED {kind[:-1]} {name}"); changed += 1
    print(f"{changed} differences")


def of_files(path, sources):
    """The same digests for files copied from anywhere, a real phone included (phone-run.sh): a preferences
    plist by its keys, a JSON file by what it says. No value is written, only its digest."""
    files, keys = {}, {}
    for full in sources:
        name = os.path.basename(full)
        data = open(full, "rb").read()
        if name.endswith(".plist"):
            for key, value in plistlib.loads(data).items():
                keys[name + " :: " + key] = digest(value)
        elif name.endswith(".json"):
            files[name] = ["json", digest(data)]
        else:
            files[name] = [len(data), hashlib.md5(data).hexdigest()[:12]]
    json.dump({"files": files, "keys": keys}, open(path, "w"), indent=0, sort_keys=True)
    print(f"digests {path}: {len(files)} files, {len(keys)} preference keys")


if len(sys.argv) < 4 or sys.argv[1] not in ("snap", "diff", "files"):
    print(__doc__)
    sys.exit(1)
if sys.argv[1] == "snap":
    snap(sys.argv[2], sys.argv[3])
elif sys.argv[1] == "files":
    of_files(sys.argv[2], sys.argv[3:])
else:
    diff(sys.argv[2], sys.argv[3])
