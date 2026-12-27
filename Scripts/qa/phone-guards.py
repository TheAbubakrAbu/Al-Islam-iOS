#!/usr/bin/env python3
"""phone-guards.py <copy of the source>: the lines that keep a stopwatch run from recording anything about
its owner. They go into a frozen COPY of the source (phone-build.sh makes it), never into the repo.

In a launch that carries -transitionProbe the app then leaves alone:
  - a hadith's Last Read and History, and the stats (the first two guards, 2026-12-23);
  - the Quran's Last Read (surah, ayah and its date), so also the Last Read widget, which is drawn from it;
  - the Quran's reading and listening histories, and the count of how often each surah was opened;
  - the Quran and Hadith recent searches;
  - the ledger behind the "rate this app" prompt (it counts every launch as a session and every second
    in front as use, and a development build really shows the prompt when the ledger says so).
Everything else the app stores on its own at any launch (the day's prayer times, a book's size once it
has been read from the pack) is not a record of what its owner did and is left as it is.

How it was proven: Scripts/qa/records.py (Performance Handoff, "The record guards") lists every stored key and file
before and after a walk on a simulator. Run it again after adding a walk that does something new.

Each guard names one line as the commit has it and what the copy gets instead. A line that is not there
exactly once stops the build: the code moved, and the guard has to be read again, not guessed.
Applied twice, a guard changes nothing."""
import os
import sys

PROBE = 'ProcessInfo.processInfo.arguments.contains("-transitionProbe")'
MARK = "// phone-guards.py"

# (file, the line as the commit has it, what replaces it)
GUARDS = [
    ("iPhone/Hadith/Models/HadithStore.swift",
     "    func recordLastRead(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {",
     "    func recordLastRead(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {\n"
     f"        if {PROBE} {{ return }} // phone-build.sh: a stopwatch run leaves Last Read and History alone"),
    ("iPhone/Settings/Profile/UsageLog.swift",
     "    static var isRecording: Bool { UserDefaults.standard.object(forKey: recordingKey) as? Bool ?? true }",
     f"    static let isProbeRun = {PROBE} // phone-build.sh\n"
     "    static var isRecording: Bool { !isProbeRun && (UserDefaults.standard.object(forKey: recordingKey) as? Bool ?? true) }"),
    # The Quran's Last Read: the one write of a whole position, and the two single setters.
    ("iPhone/Settings/Model/Settings.swift",
     "    func record(surah: Int, ayah: Int, at timestamp: Double) {",
     "    func record(surah: Int, ayah: Int, at timestamp: Double) {\n"
     f"        if {PROBE} {{ return }} {MARK}: a stopwatch run leaves the Quran's Last Read alone"),
    ("iPhone/Settings/Model/Settings.swift",
     "            UserDefaults.standard.set(newValue, forKey: Self.surahKey)",
     f"            if {PROBE} {{ return }} {MARK}\n"
     "            UserDefaults.standard.set(newValue, forKey: Self.surahKey)"),
    ("iPhone/Settings/Model/Settings.swift",
     "            UserDefaults.standard.set(newValue, forKey: Self.ayahKey)",
     f"            if {PROBE} {{ return }} {MARK}\n"
     "            UserDefaults.standard.set(newValue, forKey: Self.ayahKey)"),
    ("iPhone/Settings/Model/Settings.swift",
     "    func recordSurahOpened(_ surahID: Int) {",
     "    func recordSurahOpened(_ surahID: Int) {\n"
     f"        if {PROBE} {{ return }} {MARK}: nor the count of how often a surah was opened"),
    # The three histories on the Quran tab's own page are stored by these and by nothing else.
    ("iPhone/Quran/Playback/QuranPlayer.swift",
     "    private func persistReadingHistory() {",
     "    private func persistReadingHistory() {\n"
     f"        if {PROBE} {{ return }} {MARK}"),
    ("iPhone/Quran/Playback/QuranPlayer.swift",
     "    private func persistListeningHistory() {",
     "    private func persistListeningHistory() {\n"
     f"        if {PROBE} {{ return }} {MARK}"),
    ("iPhone/Quran/Playback/QuranPlayer.swift",
     "    private func persistAyahListeningHistory() {",
     "    private func persistAyahListeningHistory() {\n"
     f"        if {PROBE} {{ return }} {MARK}"),
    ("iPhone/Settings/Model/SettingsQuran.swift",
     "    func addQuranSearchHistory(_ query: String) {",
     "    func addQuranSearchHistory(_ query: String) {\n"
     f"        if {PROBE} {{ return }} {MARK}"),
    ("iPhone/Settings/Model/Settings.swift",
     "    func addHadithSearchHistory(_ query: String) {",
     "    func addHadithSearchHistory(_ query: String) {\n"
     f"        if {PROBE} {{ return }} {MARK}"),
    # The review prompt's ledger is fed from here on: never started, it counts nothing and asks nothing.
    ("iPhone/AppReview.swift",
     "    func start() {",
     "    func start() {\n"
     f"        if {PROBE} {{ return }} {MARK}: no session, no seconds of use, no prompt"),
]

# The build says what it holds: the first line of every result file (`ProbeGuards`, StressWalker.swift).
# A copy of a commit from before 2026-12-25 has no such line; its build then says nothing, and a session
# that asks (phone-run.sh, part Q) opens no Quran reader on it.
SAYS = ("iPhone/Helpers/System/StressWalker.swift",
        '    static let inPlace = "none" // phone-guards.py rewrites this line in the copy',
        '    static let inPlace = "hadith quran histories counts searches review stats" // phone-guards.py')


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 1
    src = sys.argv[1].rstrip("/")
    texts, put, there = {}, 0, 0
    for path, old, new in GUARDS:
        full = f"{src}/{path}"
        try:
            text = texts.get(full) or open(full, encoding="utf-8").read()
        except OSError:
            print(f"guards: {path} is not in the copy, not building")
            return 1
        if new in text:
            there += 1
        elif text.count(old) == 1:
            text = text.replace(old, new)
            put += 1
        else:
            print(f"guards: {path} holds this line {text.count(old)} times, not once, not building:\n    {old.strip()}")
            return 1
        texts[full] = text
    path, old, new = SAYS
    full = f"{src}/{path}"
    try:
        text = open(full, encoding="utf-8").read()
    except OSError:
        text = ""
    says = new in text or text.count(old) == 1
    if text.count(old) == 1:
        texts[full] = text.replace(old, new)
    for full, text in texts.items():
        # only what changed: a file written again, even with the same words, is compiled again
        if not os.path.exists(full) or open(full, encoding="utf-8").read() != text:
            open(full, "w", encoding="utf-8").write(text)
    if not says:
        print("records: this copy's stopwatch cannot say which guards it holds (a commit from before 2026-12-25): "
              "a session that asks will open no Quran reader on it")
    print(f"records: {len(GUARDS)} guards in the copy ({put} put in now, {there} already there): a -transitionProbe "
          "launch leaves Last Read (Quran and hadith), the histories, the counts, the stats and the review ledger alone")
    return 0


if __name__ == "__main__":
    sys.exit(main())
