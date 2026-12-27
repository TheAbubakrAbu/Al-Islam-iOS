#!/usr/bin/env python3
"""Do the app's web sources open, and on the article they are listed as?

On 2026-12-26 seven IslamQA sources under the stories of the prophets led to "page not found", and five more opened
an article on something else ("Stories of the Prophets" led to one on Allah's punishment). A number is easy to get
wrong and nothing in the app notices, so this opens every one and reads the page's own title.

    python3 Scripts/qa/source_links.py              # the articles' sources (ArticleSource in IslamSearch.swift): about a minute
    python3 Scripts/qa/source_links.py --all        # every web address in the Swift sources as well, opened only

A title that differs is not always wrong: the page's may be in Arabic, or longer. Read each line it prints. A site that
refuses scripts (sunnah.com, dorar.net) answers 403 and is fine in a browser. Needs the network; sends nothing but the address.
"""
import collections, html, pathlib, re, subprocess, sys, threading, unicodedata

ROOT = pathlib.Path(__file__).resolve().parents[2]
AGENT = 'Mozilla/5.0 (Macintosh) AppleWebKit/605 Safari/605'
SOURCE = re.compile(r'ArticleSource\(title:\s*"((?:[^"\\]|\\.)*)",\s*subtitle:\s*"((?:[^"\\]|\\.)*)",\s*url:\s*"([^"]+)"')


def opened(url):
    """(status, the page's title)."""
    for _ in range(3):
        done = subprocess.run(['curl', '-sL', '-m', '30', '-A', AGENT, '-w', '\n%{http_code}', url], capture_output=True)
        page, _, status = done.stdout.decode('utf8', 'ignore').rpartition('\n')
        title = re.search(r'<title[^>]*>(.*?)</title>', page, re.S)
        if status == '200' and title or status in ('403', '404'):
            break
    return status, html.unescape(title[1]).strip() if title else ''


def words(text):
    text = unicodedata.normalize('NFKD', re.sub(r'\\u\{\w+\}', ' ', text).lower())
    return set(re.sub(r'[^a-z\u0621-\u064a0-9 ]', '', text.replace('-', ' ')).split())


def main():
    swift = {p: p.read_text(errors='ignore') for p in (ROOT / 'iPhone').rglob('*.swift')}
    listed = [(m[1], m[2], m[3], f'{p.name}:{t.count(chr(10), 0, m.start()) + 1}') for p, t in swift.items() for m in SOURCE.finditer(t)]
    urls = {url for _, _, url, _ in listed}
    if '--all' in sys.argv:
        urls |= {u.rstrip('.,;') for t in swift.values() for u in re.findall(r'https?://[^"\s)<>\\]+(?=["\s)<>])', t) if '%' not in u or '%D' in u}
    hosts, found = collections.defaultdict(list), {}
    for url in sorted(urls):
        hosts[url.split('/')[2]].append(url)

    def work(part):
        for url in part:
            found[url] = opened(url)
    # Six at a time from the site most of them are on, one from any other.
    threads = [threading.Thread(target=work, args=(part[i::6 if len(part) > 40 else 1],))
               for part in hosts.values() for i in range(6 if len(part) > 40 else 1)]
    for thread in threads: thread.start()
    for thread in threads: thread.join()

    dead = [(u, s) for u, (s, _) in sorted(found.items()) if s not in ('200', '206')]
    for url, status in dead:
        print(f'{status}  {url}  ' + ', '.join(w for _, _, u, w in listed if u == url))
    differ = 0
    for title, publisher, url, where in listed:
        status, page = found[url]
        page = re.split(r' - (?:Islam Question|الإسلام سؤال)', page)[0]
        mine, theirs = words(title), words(page)
        if status == '200' and theirs and len(mine & theirs) < 0.6 * min(len(mine), len(theirs)) and 'Arabic' not in publisher:
            differ += 1
            print(f'TITLE  {where}  {url}\n    app:  {title}\n    page: {page}')
    print(f'{len(found)} addresses, {len(dead)} not opened, {differ} titles to read')
    sys.exit(1 if any(s == '404' for _, s in dead) else 0)


if __name__ == '__main__':
    main()
