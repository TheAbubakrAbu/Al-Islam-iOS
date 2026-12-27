#!/usr/bin/env python3
"""Which slice each view needs (Performance Guide, section 18, Stage 3), and what is still wrong.

For every Swift file under iPhone/ and Apple Watch/ this prints, per file:
  - the `@ObservedObject var settings = Settings.shared` structs it still has (the migration backlog),
  - the slices it observes,
  - every `settings.x` / `Settings.shared.x` read, resolved to the slice that owns `x`: a stored field
    by the key table (Scripts/qa/settings_slices.json), a computed property or method by the stored
    fields ITS body reads (one level, over Settings.swift / SettingsQuran.swift / SettingsAdhan.swift),
  - a STALE line for a field read through an observed slice's forwarder that the slice does not own
    (the compiler already stops `quran.showDuha`; this catches the `Settings.shared.showDuha` escape
    in a body that observes only `QuranDisplay`).

`--stale` holds every View struct to one rule (2026-11-29, after the hadith reader kept its old text
size until it was left and reopened): a view that DRAWS from a setting is re-rendered when that
setting changes, by one of two routes, and the scan checks both.

  STALE  the view reads the setting live (in its body, a computed property, a function) and does
         not observe the slice that owns it. It waits for an ancestor to rebuild it, which works
         only where one happens to. Fix: observe the slice.
  HOST   the view takes a snapshot of the setting when it is created (a stored property whose
         default reads `Settings.shared`, a default parameter of its `init`, a read in the
         `init`'s body), so it can only be refreshed by being rebuilt, and a view that builds it
         does not observe the slice. Fix: observe the slice in that host. An Equatable row that
         takes its inputs this way is meant not to observe: an observer on it would redraw every
         visible row for one row's change, and would still draw the old snapshot.
         (A `...Signature` snapshot is the exception when the row observes the slice itself: it
         is compared in `==`, never drawn, so the row's own observation is enough.)

A member that returns nothing (`hapticFeedback()`, a setter, a toggle) is an action, not something
the view draws, and is not counted. A deliberate one-time read goes in `ALLOW` below with its reason.

    python3 Scripts/qa/settings_observers.py            # the full report
    python3 Scripts/qa/settings_observers.py --backlog  # files still observing Settings, with counts
    python3 Scripts/qa/settings_observers.py --stale    # exit 1 on a STALE or HOST line
"""
import json, os, re, sys, collections, functools

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
def model_files():
    """Settings.swift, its two extension files, and every other file that extends `Settings`."""
    found = []
    for top in ('iPhone', 'Apple Watch'):
        for dp, _, fs in os.walk(os.path.join(ROOT, top)):
            for f in fs:
                if not f.endswith('.swift'): continue
                path = os.path.join(dp, f)
                text = open(path, encoding='utf-8', errors='ignore').read()
                if 'final class Settings' in text or re.search(r'^(?:private |fileprivate )?extension Settings\b', text, re.M):
                    found.append(path)
    return sorted(found)


MODEL = model_files()
# Members whose bodies say nothing about their inputs: a per-screen defaults key (`advanced`) that
# `setAdvanced` routes under `advancedSettings`, and pure formatters.
MANUAL = {
    'advanced': {'SystemSettings'}, 'anyAdvancedSettings': {'SystemSettings'}, 'advancedBinding': {'SystemSettings'},
    # Write counters bumped by the content setters, read instead of hashing the blobs.
    'trackerGeneration': {'PrayerTracker'},
    'contentGeneration': {'PrayerTracker', 'QuranContent', 'QuranCounts', 'IslamSettings', 'HadithSettings'},
    'trackerStats': {'PrayerTracker'},
    'profileStatsStamp': {'PrayerTracker', 'QuranContent', 'QuranCounts', 'IslamSettings', 'HadithSettings'},
    'surahOpenCount': {'QuranCounts'}, 'surahPlayCount': {'QuranCounts'},
    # Keyed caches and per-prayer lookups by name, whose bodies name no field.
    'isIslamResourceFavorite': {'IslamSettings'}, 'toggleIslamResourceFavorite': {'IslamSettings'},
    'notificationMode': {'AdhanSettings'}, 'setNotificationMode': {'AdhanSettings'}, 'cycleNotificationMode': {'AdhanSettings'},
    'ownsTravelingModeAutoCheck': {'AdhanSettings'}, 'ownsAutomaticCalculationCheck': {'AdhanSettings'},
    'alertToneSoundFilename': {'AdhanSettings'}, 'adhanFullSoundResource': {'AdhanSettings'},
    'recommendedCalculationMethod': {'AdhanSettings', 'LiveState'}, 'canonicalPrayerCalculationMethod': set(),
    'lastRead': {'ReadingState'}, 'recordLastRead': {'ReadingState'},
    # Pure folds and formatters: no slice.
    'cleanSearch': set(), 'cleanSearchKeepingHamza': set(), 'cleanSearchIgnoringSilentArabicLetters': set(),
    'foldedTransliterationForSearch': set(), 'formatDate': set(), 'hijriCalendar': set(), 'canMarkPrayer': set(),
    'objectWillChange': set(),
    # The daily key turns on the rollover switch (the Fajr boundary itself is a DailyRollover event).
    'dailyDayKey': {'SystemSettings'}, 'dailyDayIndex': {'SystemSettings'}, 'nextDailyRollover': {'SystemSettings'},
    # Counts served from the khatm and revision caches (loaded from their Data fields).
    'khatmCompletedAyahCount': {'QuranContent'}, 'revisionRevisedCount': {'QuranContent'},
    # Actions a view calls from a closure; nothing it draws comes from them.
    'refreshQuranWidgets': set(), 'reloadWidgets': set(), 'scheduleNotifications': set(),
    'fetchPrayerTimes': set(), 'fetchPrayerTimesDebounced': set(), 'requestNotificationAuthorization': set(),
    'requestLocationAuthorization': set(), 'requestLocationIfUndetermined': set(), 'refreshLocationIfStale': set(),
    'resetAllSettings': set(), 'overrideAutomaticCalculationKeepingPrevious': set(), 'overrideTravelingMode': set(),
    'confirmAutomaticCalculationChange': set(), 'confirmTravelAutomaticChange': set(), 'resetTravelAutomaticFlags': set(),
    'setTravelingModeManually': set(), 'snoozePermissionAlert': set(), 'markRevisionAyahRevised': set(),
    'beginLocationRefinementForCompass': set(), 'endLocationRefinement': set(), 'updateCurrentAndNextPrayer': set(),
    'updateDates': set(), 'recordTrackerMark': set(), 'setTrackerExempt': set(),
}
SLICES = json.load(open(os.path.join(ROOT, 'Scripts/qa/settings_slices.json')))
FIELD_SLICE = {}
for slice_name, info in SLICES.items():
    for f in info['fields']: FIELD_SLICE[f] = slice_name
    for k in info['keys']: FIELD_SLICE.setdefault(k, slice_name)
# Live state that is not Settings' to publish: a body reading these must observe LiveState / ReadingState.
LIVE = {'currentPrayer': 'LiveState', 'nextPrayer': 'LiveState', 'prayers': 'LiveState', 'prayersData': 'LiveState',
        'currentLocation': 'LiveState', 'lastReadSurah': 'ReadingState', 'lastReadAyah': 'ReadingState',
        'lastReadTimestamp': 'ReadingState'}

OBS_SETTINGS = re.compile(r'@ObservedObject (?:private )?var settings = Settings\.shared')
OBS_SLICE = re.compile(r'@ObservedObject (?:private )?var (\w+) = (%s)\.shared' % '|'.join(SLICES))
READ = re.compile(r'\b(?:settings|Settings\.shared)\.([A-Za-z_][A-Za-z0-9_]*)')
SLICE_READ = re.compile(r'\b(%s)\.shared\.([A-Za-z_][A-Za-z0-9_]*)' % '|'.join(SLICES))


def member_bodies():
    """name -> set of stored fields its body reads, for every func / computed var in the model files."""
    bodies = {}
    # Members sit at four spaces inside `final class Settings {` / `extension Settings {`; anchoring
    # there keeps a `let` inside a function body from being read as a member of its own.
    head = re.compile(r'^ {4}(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|internal|private|fileprivate|static|final|override|nonisolated|@MainActor)\s+)*'
                      r'(?:func|var|let)\s+([A-Za-z_][A-Za-z0-9_]*)')
    top = re.compile(r'^(?:private |fileprivate |public |final )*(class|struct|enum|extension|protocol|actor)\s+(\w+)')
    for path in MODEL:
        lines = open(path, encoding='utf-8', errors='ignore').read().split('\n')
        i = 0; inside_settings = False
        while i < len(lines):
            t = top.match(lines[i])
            if t:
                # Only members of `Settings` itself (the class and its extensions), never of another
                # type that shares the file (`current`, `compute` and other everyday names elsewhere).
                inside_settings = t.group(2) == 'Settings'
            m = head.match(lines[i]) if inside_settings else None
            if not m:
                i += 1; continue
            name = m.group(1)
            # A body starts at the first `{` before the NEXT member declaration; a stored property
            # followed by a member with a body has none (it used to swallow that next member).
            k = i; has_body = False
            while k < len(lines):
                if k > i and head.match(lines[k]): break
                if '{' in lines[k]: has_body = True; break
                k += 1
            if not has_body:
                i += 1; continue
            depth = 0; started = False; body = []
            j = i
            while j < len(lines):
                body.append(lines[j])
                depth += lines[j].count('{') - lines[j].count('}')
                if '{' in lines[j]: started = True
                if started and depth <= 0: break
                j += 1
            text = '\n'.join(body)
            # Every identifier: stored fields resolve directly, other members resolve through their own
            # bodies (`isHafsDisplay` reads `displayQiraahForArabic`, which reads `displayQiraah`).
            bodies.setdefault(name, set()).update(re.findall(r'\b([A-Za-z_][A-Za-z0-9_]*)\b', text))
            is_func = re.search(r'\bfunc\s+' + re.escape(name), lines[i]) is not None
            # A function that answers something (`-> T`) is part of what its caller reads; one that
            # returns nothing is a side effect (a widget refresh, a nag answer) whose reads are not.
            signature = '\n'.join(lines[i:k + 1])
            KIND[name] = 'func' if is_func and '->' not in signature else 'var'
            i = j + 1
    return bodies


KIND = {}
BODIES = member_bodies()


def resolve(member, depth=0, seen=None):
    """The slices a member read needs: a stored field's owner, or the owners of what a member reads."""
    if member in LIVE: return {LIVE[member]}
    if member in FIELD_SLICE: return {FIELD_SLICE[member]}
    if member in MANUAL: return set(MANUAL[member])
    if depth >= 4 or member not in BODIES: return set()
    seen = seen or set()
    needs = set()
    for ident in BODIES[member]:
        if ident == member or ident in seen: continue
        if ident in FIELD_SLICE or ident in LIVE or ident in MANUAL:
            needs |= resolve(ident, depth + 1, seen | {member})
        elif ident in BODIES and KIND.get(ident) == 'var':
            # A computed property is part of what the member answers; a function it CALLS is a side
            # effect (a widget refresh, a nag answer) whose reads are not the caller's inputs.
            needs |= resolve(ident, depth + 1, seen | {member})
    return needs


STRUCT = re.compile(r'^(\s*)(?:(?:private|fileprivate|public|internal)\s+)?struct\s+(\w+)\s*(?:<[^>]*>)?\s*:\s*([^{]*)\{', re.M)


def struct_extents(text):
    """[(name, conformances, start, end)] for every struct, end = index after its closing brace."""
    out = []
    for m in STRUCT.finditer(text):
        depth = 0; i = m.end() - 1
        while i < len(text):
            c = text[i]
            if c == '{': depth += 1
            elif c == '}':
                depth -= 1
                if depth == 0: break
            i += 1
        out.append((m.group(2), m.group(3), m.start(), i + 1))
    return out


# Views whose read is a deliberate one-time read, with the reason. "File.swift:Struct".
ALLOW = {
    'LaunchScreen.swift:LaunchScreen': 'hapticOn is read once, in the action that plays the launch haptic',
    'TajweedTestViews.swift:TajweedTestSessionView': 'the visible rules are read when a round is built, by design',
    'ArticleLength.swift:ArticleLengthQuestion': 'read and written inside the question\'s own button actions',
    'ArticleLength.swift:ArticleLengthPage': 'read in the action that decides whether to ask',
    'MapView.swift:MapView': 'the map opens on the home city once: a seed for its own region state',
    'WidgetGalleryView.swift:WidgetGalleryView': 'DEBUG gallery, opened fresh for each look',
    'PreviewSupport.swift:AlIslamPreviewContainer': 'Xcode previews only',
    'GlanceCard.swift:GlanceTile': 'Equatable: the accent is an input, and the wash changes only with it',
    'PrayerList.swift:PrayerCellWell': 'one per cell: the accent is an input, and the wash changes only with it',
    'PrayerList.swift:RakahCounts': 'the accent is an input, and the wash changes only with it',
    'QiblaView.swift:QiblaView': 'hapticOn is read as each tick is played',
    'ProfileDashboard.swift:HeatmapScrub': 'the day is counted under the finger, when it moves',
}

VIEW_CONF = re.compile(r'\b(View|ViewModifier|DynamicProperty)\b')
# A stored property with a default value, on one line: `var x: T = <expr>` / `private let x = <expr>`.
STORED = re.compile(r'^(?P<indent>[ \t]*)(?P<attrs>(?:@\w+(?:\([^)\n]*\))?[ \t]+)*)'
                    r'(?:(?:private|fileprivate|internal|public)[ \t]+)?(?:let|var)[ \t]+(?P<name>\w+)\b[^=\n{]*=[ \t]*(?P<expr>[^\n]*)$', re.M)
EXTENSION = re.compile(r'^(?:private |fileprivate |public )?extension\s+(\w+)[^{\n]*\{', re.M)
INIT = re.compile(r'^(?P<indent>[ \t]*)(?:(?:private|fileprivate|internal|public)[ \t]+)?init\??\(', re.M)


def matching(text, start, open_ch, close_ch):
    """The index of the bracket that closes the one at `start`."""
    depth = 0; i = start
    while i < len(text):
        if text[i] == open_ch: depth += 1
        elif text[i] == close_ch:
            depth -= 1
            if depth == 0: return i
        i += 1
    return len(text) - 1


def split_top_level(text):
    """`text` cut at the commas that are not inside brackets: an initializer's parameters."""
    parts = []; depth = 0; last = 0
    for i, c in enumerate(text):
        if c in '([{<': depth += 1
        elif c in ')]}>': depth -= 1
        elif c == ',' and depth == 0:
            parts.append(text[last:i]); last = i + 1
    parts.append(text[last:])
    return parts


def is_draw_input(member):
    """False for an action: a member that returns nothing (a haptic, a setter, a toggle)."""
    return KIND.get(member) != 'func'


def view_structs(path, text):
    """Every View struct of a file, nested ones cut out of their parents, with what it observes and reads.

    `live` are the slices of the settings it reads when it renders; `snapshots` maps a stored
    property to the slices of the setting its default captures when the view is created.
    """
    extents = struct_extents(text)
    out = []
    for name, conf, start, end in extents:
        if not VIEW_CONF.search(conf): continue
        body = text[start:end]
        for _, _, s2, e2 in extents:
            if s2 > start and e2 <= end:
                body = body[:s2 - start] + re.sub(r'[^\n]', ' ', body[s2 - start:e2 - start]) + body[e2 - start:]
        head = body[:body.index('{')] if '{' in body else body
        decl_line = head.split('\n')[-1] if '\n' in head.rstrip('\n') else head
        decl_indent = len(text[text.rfind('\n', 0, text.find('struct', start)) + 1:text.find('struct', start)]) \
            - len(text[text.rfind('\n', 0, text.find('struct', start)) + 1:text.find('struct', start)].lstrip(' \t'))
        member_indent = decl_indent + 4
        observed = {m.group(2) for m in OBS_SLICE.finditer(body)}
        # `@Environment(\\.appearance)` is the root's snapshot of the accent, the theme, the color
        # scheme and the glass (`AppearanceEnvironment`): every `AppearanceSettings` key is in it, and
        # a change to one re-renders whoever reads the environment value.
        if re.search(r'@Environment\(\\\.appearance\)', body): observed.add('AppearanceSettings')
        live_obs = set(re.findall(r'@ObservedObject (?:private )?var \w+ = (LiveState|ReadingState)\.shared', body))
        snapshots = {}
        live_text = body
        for m in STORED.finditer(body):
            if len(m.group('indent').expandtabs(4)) != member_indent: continue
            if m.group('name') == 'settings': continue
            reads = [r for r in READ.findall(m.group('expr')) if is_draw_input(r)]
            if not reads: continue
            # The line is not a live read either way; cut it out of what the body reads.
            live_text = live_text[:m.start()] + ' ' * (m.end() - m.start()) + live_text[m.end():]
            # A `@State` (or `@AppStorage`) seeded from a setting is the view's own editing state.
            if re.search(r'@(State|AppStorage|SceneStorage|FocusState|GestureState)\b', m.group('attrs')): continue
            needs = {}
            for r in reads:
                for o in resolve(r):
                    if o not in ('LiveState', 'ReadingState'): needs.setdefault(o, []).append(r)
            if needs: snapshots[m.group('name')] = needs
        # An initializer reads at creation too: a parameter's default (`accent: AccentColor =
        # Settings.shared.accentColor`) is a snapshot the caller can hand in instead, a read in its
        # body (`self.sizeIndex = Settings.shared.arabicLetterSizeIndex`) one it cannot.
        for m in INIT.finditer(body):
            if len(m.group('indent').expandtabs(4)) != member_indent: continue
            close = matching(body, m.end() - 1, '(', ')')
            brace = body.find('{', close)
            if brace == -1: continue
            end_brace = matching(body, brace, '{', '}')
            for param in split_top_level(body[m.end():close]):
                if '=' not in param: continue
                declaration, default = param.split('=', 1)
                label = (re.findall(r'[A-Za-z_]\w*', declaration) or ['init'])[0]
                for r in READ.findall(default):
                    if not is_draw_input(r): continue
                    for o in resolve(r):
                        if o not in ('LiveState', 'ReadingState'):
                            snapshots.setdefault('init' if label == '_' else label, {}).setdefault(o, []).append(r)
            for line in body[brace:end_brace].split('\n'):
                if 'State(' in line: continue   # a `@State` seeded from a setting: the view's own state
                for r in READ.findall(line):
                    if not is_draw_input(r): continue
                    for o in resolve(r):
                        if o not in ('LiveState', 'ReadingState'):
                            snapshots.setdefault('init', {}).setdefault(o, []).append(r)
            live_text = live_text[:m.start()] + re.sub(r'[^\n]', ' ', live_text[m.start():end_brace + 1]) + live_text[end_brace + 1:]
        live = {}; live_state = {}
        for r in sorted(set(READ.findall(live_text))):
            if not is_draw_input(r): continue
            for o in resolve(r):
                if o in ('LiveState', 'ReadingState'):
                    if o not in live_obs: live_state.setdefault(o, []).append(r)
                elif o not in observed: live.setdefault(o, []).append(r)
        out.append({
            'path': path, 'name': name, 'start': start, 'end': end, 'observed': observed,
            'whole': OBS_SETTINGS.search(body) is not None,
            'private': re.search(r'\b(private|fileprivate)\s+struct\s+' + re.escape(name) + r'\b', text[max(0, start - 4):end]) is not None,
            'live': live, 'live_state': live_state, 'snapshots': snapshots, 'observes_live': live_obs,
        })
    return out


@functools.lru_cache(maxsize=None)
def preview_extents(text):
    """The `#Preview { ... }` blocks of a file: Xcode canvases, which host nothing in the app."""
    out = []
    for m in re.finditer(r'^#Preview\b[^{\n]*\{', text, re.M):
        depth = 0; i = m.end() - 1
        while i < len(text):
            if text[i] == '{': depth += 1
            elif text[i] == '}':
                depth -= 1
                if depth == 0: break
            i += 1
        out.append((m.start(), i))
    return out


def call_sites(name, text):
    """(offset, the call's argument text) for every `Name(` in `text` that is not the declaration."""
    # The plain search first: nearly every file says nothing of nearly every view.
    if name + '(' not in text: return
    previews = preview_extents(text)
    for m in re.finditer(r'(?<![\w.])' + re.escape(name) + r'\(', text):
        line_start = text.rfind('\n', 0, m.start()) + 1
        if re.match(r'\s*(///|//)', text[line_start:m.start()]): continue
        if any(a <= m.start() < b for a, b in previews): continue
        depth = 0; i = m.end() - 1
        while i < len(text):
            if text[i] == '(': depth += 1
            elif text[i] == ')':
                depth -= 1
                if depth == 0: break
            i += 1
        yield m.start(), text[m.end():i]


def stale_report(files):
    """The STALE and HOST lines (see the module docstring). Returns how many are not allowed."""
    texts = {}; structs = []; by_name = collections.defaultdict(list)
    for path in files:
        if 'Settings/Model/' in path: continue
        text = open(path, encoding='utf-8', errors='ignore').read()
        texts[path] = text
        for v in view_structs(path, text):
            structs.append(v); by_name[v['name']].append(v)

    def host_at(path, offset):
        """The View struct whose code holds `offset`: the innermost struct, or the type an extension extends."""
        inside = [v for v in structs if v['path'] == path and v['start'] <= offset < v['end']]
        if inside: return min(inside, key=lambda v: v['end'] - v['start'])
        text = texts[path]
        for m in EXTENSION.finditer(text):
            depth = 0; i = m.end() - 1
            while i < len(text):
                if text[i] == '{': depth += 1
                elif text[i] == '}':
                    depth -= 1
                    if depth == 0: break
                i += 1
            if m.start() <= offset < i:
                same_file = [v for v in by_name.get(m.group(1), []) if v['path'] == path]
                candidates = same_file or by_name.get(m.group(1), [])
                return candidates[0] if candidates else None
        return None

    bad = 0
    for v in sorted(structs, key=lambda v: (v['path'], v['start'])):
        rel = os.path.relpath(v['path'], ROOT)
        key = f"{os.path.basename(v['path'])}:{v['name']}"
        allowed = ALLOW.get(key)
        if v['whole']:
            continue   # still observes all of Settings: the backlog's business, never stale
        if v['live']:
            what = '; '.join(f'{o}: {sorted(set(r))}' for o, r in sorted(v['live'].items()))
            if allowed: print(f'ALLOW {rel} {v["name"]}: {allowed} ({what})')
            else:
                bad += 1
                print(f'STALE {rel} {v["name"]}: observes {sorted(v["observed"] | v["observes_live"])}, reads ' + what)
        if v['live_state']:
            print(f'NOTE  {rel} {v["name"]}: pre-existing (Phase 1 step 6 rule): reads '
                  + '; '.join(f'{o}: {sorted(set(r))}' for o, r in sorted(v['live_state'].items())))
        if not v['snapshots']: continue
        search = {v['path']: texts[v['path']]} if v['private'] else texts
        for path, text in search.items():
            for offset, args in call_sites(v['name'], text):
                if v['path'] == path and v['start'] <= offset < v['end']: continue
                host = host_at(path, offset)
                if host is not None and host is v: continue
                missing = {}
                for prop, needs in v['snapshots'].items():
                    if re.search(r'(?<![\w.])' + re.escape(prop) + r'\s*:', args): continue   # handed in, not defaulted
                    for o, reads in needs.items():
                        # A render signature is only ever compared (`==`), never drawn: a row that
                        # observes the slice itself re-renders from live reads, whatever its host does.
                        if prop.endswith('Signature') and o in v['observed']: continue
                        if host is None or (o not in host['observed'] and not host['whole']):
                            missing.setdefault(o, set()).update(reads)
                if not missing: continue
                line = text.count('\n', 0, offset) + 1
                where = f'{os.path.relpath(path, ROOT)}:{line}'
                who = host['name'] if host else '(no View struct around it)'
                what = '; '.join(f'{o}: {sorted(r)}' for o, r in sorted(missing.items()))
                host_key = f"{os.path.basename(path)}:{host['name']}" if host else None
                reason = allowed or (ALLOW.get(host_key) if host_key else None)
                if reason: print(f'ALLOW {where} {who} builds {v["name"]}: {reason} ({what})')
                else:
                    bad += 1
                    print(f'HOST  {where} {who} builds {v["name"]}, which snapshots {what}, and does not observe it')
    return bad


def scan(path):
    s = open(path, encoding='utf-8', errors='ignore').read()
    settings_observers = len(OBS_SETTINGS.findall(s))
    slices = {m.group(2) for m in OBS_SLICE.finditer(s)}
    reads = set(READ.findall(s)) | {m.group(2) for m in SLICE_READ.finditer(s)}
    needs = collections.defaultdict(set)
    unknown = set()
    for r in sorted(reads):
        owners = resolve(r)
        if owners:
            for o in owners: needs[o].add(r)
        else:
            unknown.add(r)
    return settings_observers, slices, needs, unknown


def main():
    files = []
    for top in ('iPhone', 'Apple Watch'):
        for dp, _, fs in os.walk(os.path.join(ROOT, top)):
            for f in fs:
                if f.endswith('.swift'): files.append(os.path.join(dp, f))
    backlog = '--backlog' in sys.argv; stale_only = '--stale' in sys.argv
    stale = 0; total_observers = 0; files_with = 0
    if stale_only:
        stale = stale_report(sorted(files))
        print(f'{stale} stale views'); sys.exit(1 if stale else 0)
    for path in sorted(files):
        if 'Settings/Model/' in path: continue
        n, slices, needs, unknown = scan(path)
        if n == 0 and not slices: continue
        rel = os.path.relpath(path, ROOT)
        total_observers += n; files_with += 1 if n else 0
        if backlog:
            if n: print(f'{n:3d}  {rel}  needs {sorted(needs)}')
            continue
        print(f'{rel}: settings observers {n}, slices {sorted(slices) or "-"}')
        for o in sorted(needs): print(f'    {o:20s} {sorted(needs[o])}')
        if unknown: print(f'    {"(unresolved)":20s} {sorted(unknown)}')
    if backlog: print(f'\n{total_observers} Settings observers in {files_with} files')


if __name__ == '__main__':
    main()
