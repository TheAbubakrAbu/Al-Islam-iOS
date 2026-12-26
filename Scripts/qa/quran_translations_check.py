#!/usr/bin/env python3
"""Asks the sources for every translation and voice the app lists (2026-12-15). Needs the internet.

    python3 Scripts/qa/quran_translations_check.py            # every text, and 12 ayahs of every voice
    python3 Scripts/qa/quran_translations_check.py --voices   # the voices alone
    python3 Scripts/qa/quran_translations_check.py --texts    # the texts alone
    python3 Scripts/qa/quran_translations_check.py --ayahs 60 # more of each voice

Read from the Swift tables themselves (iPhone/Quran/Models/QuranTranslations.swift and
iPhone/Quran/Playback/TranslationVoice.swift), so it checks what ships. A text passes when all 6,236 ayahs are
there, in order, none blank: the app refuses to keep one that is not. Exits 1 on any failure.

Run it before a release. A source that drops a translation leaves readers who chose it with the copy they have,
and new readers with an error, so a failure here means taking that line out of the table.
"""
import io, json, os, random, re, sqlite3, sys, tempfile, urllib.request, zipfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
COUNTS = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,
          73,54,45,83,182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,14,11,11,18,12,12,30,52,52,44,
          28,28,20,56,40,31,50,40,46,42,29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,8,3,9,5,4,7,3,6,3,5,4,5,6]
PLACES = [(s + 1, a) for s, n in enumerate(COUNTS) for a in range(1, n + 1)]
assert len(PLACES) == 6236


def swift(path):
    return open(os.path.join(ROOT, path), encoding='utf-8').read()


def load(url, head=False):
    request = urllib.request.Request(url, method='HEAD' if head else 'GET', headers={'User-Agent': 'Mozilla/5.0'})
    with urllib.request.urlopen(request, timeout=90) as answer:
        return answer.read() if not head else (answer.status, int(answer.headers.get('Content-Length') or 0))


def texts():
    """(id, language, source) of every translation in the tables: the English ones, then every other language."""
    body = swift('iPhone/Quran/Models/QuranTranslations.swift')
    body = body[body.index('static let english: [QuranTranslation]'):]
    return re.findall(r'\.init\(id: "([^"]+)", language: "([^"]+)".*?source: \.(\w+)', body, re.S)


def voices():
    body = swift('iPhone/Quran/Playback/TranslationVoice.swift')
    body = body[body.index('static let all: [TranslationVoice]'):]
    return re.findall(r'\.init\(id: "([^"]+)", language: "([^"]+)".*?host: \.(\w+)(?:\(bitrate: (\d+)\))?\)', body, re.S)


def check_text(entry):
    key, language, source = entry
    try:
        if source == 'quranEnc':
            listed = json.loads(load(f'https://quranenc.com/api/v1/translations/list/{language}'))['translations']
            found = next((t for t in listed if t['key'] == key), None)
            if not found:
                return key, 'QuranEnc no longer lists it'
            archive = zipfile.ZipFile(io.BytesIO(load(found['database_url'])))
            name = next(n for n in archive.namelist() if n.endswith('.sqlite'))
            with tempfile.NamedTemporaryFile(suffix='.sqlite') as file:
                file.write(archive.read(name))
                file.flush()
                rows = sqlite3.connect(file.name).execute(
                    'SELECT sura, aya, translation FROM translations ORDER BY sura, aya').fetchall()
        else:
            surahs = json.loads(load(f'https://api.alquran.cloud/v1/quran/{key}'))['data']['surahs']
            rows = [(s['number'], a['numberInSurah'], a['text']) for s in surahs for a in s['ayahs']]
        if [(int(r[0]), int(r[1])) for r in rows] != PLACES:
            return key, f'{len(rows)} ayahs, or out of order'
        blank = [f'{r[0]}:{r[1]}' for r in rows if not (r[2] or '').strip()]
        return key, f'blank: {blank[:5]}' if blank else None
    except Exception as error:  # noqa: BLE001 (any failure is the finding)
        return key, repr(error)


def check_voice(entry, ayahs):
    key, _, host, bitrate = entry
    picked = [(1, 1), (2, 282), (114, 6)] + random.sample(PLACES, max(0, ayahs - 3))
    missing = []
    for surah, ayah in picked:
        name = f'{surah:03d}{ayah:03d}.mp3'
        url = {'quranEnc': f'https://d.quranenc.com/data/audio/{key}/{name}',
               'everyAyah': f'https://everyayah.com/data/translations/{key}/{name}',
               'alQuranCloud': f'https://cdn.islamic.network/quran/audio/{bitrate}/{key}/{PLACES.index((surah, ayah)) + 1}.mp3'}[host]
        try:
            status, size = load(url, head=True)
            if status != 200 or 0 < size < 2000:
                missing.append(f'{surah}:{ayah}')
        except Exception:  # noqa: BLE001
            missing.append(f'{surah}:{ayah}')
    return key, f'missing {missing[:6]}' if missing else None


def check_notes():
    """Saheeh International's notes ship in the app (Scripts/build_translation_notes.py), and QuranEnc asks for its
    latest version to be the one shown."""
    sys.path.insert(0, os.path.join(ROOT, 'Scripts'))
    import build_translation_notes
    shipped = build_translation_notes.shipped_version()
    listed = json.loads(load('https://quranenc.com/api/v1/translations/list/en'))['translations']
    found = next((str(t['version']).lstrip('v') for t in listed if t['key'] == 'english_saheeh'), None)
    return None if found == shipped else f'the app has version {shipped}, QuranEnc has {found}: rebuild with --fetch'


def main():
    ayahs = int(sys.argv[sys.argv.index('--ayahs') + 1]) if '--ayahs' in sys.argv else 12
    failed = 0
    with ThreadPoolExecutor(6) as pool:
        if '--voices' not in sys.argv:
            table = texts()
            for key, problem in pool.map(check_text, table):
                failed += problem is not None
                if problem:
                    print('TEXT ', key, problem)
            print(f'{len(table)} texts checked')
            problem = check_notes()
            failed += problem is not None
            print('NOTES', problem or 'Saheeh International is the latest version')
        if '--texts' not in sys.argv:
            table = voices()
            for key, problem in pool.map(lambda v: check_voice(v, ayahs), table):
                failed += problem is not None
                if problem:
                    print('VOICE', key, problem)
            print(f'{len(table)} voices checked, {ayahs} ayahs each')
    print('FAILED' if failed else 'All there')
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()
