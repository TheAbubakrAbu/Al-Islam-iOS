# -*- coding: utf-8 -*-
"""How the app already translates something: every catalog key containing the phrase (case-insensitive),
with its translation in one language. Read only.

    python3 lookup.py <code> "History & Insights" [--exact] [--max 25]
"""
import json, sys
CATALOG = "/Users/theabubakrabu/Downloads/Islam/Al-Islam-iOS/Resources/Localizable.xcstrings"
args = [a for a in sys.argv[1:] if not a.startswith("--")]
code, phrase = args[0], args[1]
exact = "--exact" in sys.argv
limit = int(sys.argv[sys.argv.index("--max") + 1]) if "--max" in sys.argv else 25
strings = json.load(open(CATALOG, encoding="utf-8"))["strings"]

def value(entry):
    loc = entry.get("localizations", {}).get(code)
    if not loc:
        return None
    if "stringUnit" in loc:
        return loc["stringUnit"]["value"]
    forms = loc.get("variations", {}).get("plural", {})
    return " | ".join(f"{f}: {v['stringUnit']['value']}" for f, v in forms.items())

hits = []
for key, entry in strings.items():
    if entry.get("extractionState") == "stale":
        continue
    if (key == phrase) if exact else (phrase.lower() in key.lower()):
        v = value(entry)
        if v:
            hits.append((len(key), key, v))
hits.sort()
for _, k, v in hits[:limit]:
    print(f"{k}\n    => {v}")
print(f"({len(hits)} translated keys match; {min(len(hits), limit)} shown)")
