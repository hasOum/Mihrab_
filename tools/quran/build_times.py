"""Builds assets/quran/raad_kurdi_times.json: where each Hafs verse is in Raad Al-Kurdi's surah recordings.

Usage: python3 tools/quran/build_times.py ayah-timings.csv differs-from-mp3quran.csv assets/quran/raad_kurdi_times.json
Source: https://huggingface.co/datasets/voltarostudio/quran-word-timings-mp3quran (CC BY 4.0), made on the
recordings of cdn.mp3quran.net/audio/raad-kurdi/r1/ .

FIXED, MISSING and OTHERS come from checking the recordings in December 2026 with a Quran speech
recognition model (what is said in a verse's part) and a speaker model (whose voice it is).

Output: {"times": [[start, end, start, end, ...] for each surah], in milliseconds,
         "missing": [Hafs verse ids the recording leaves out or cuts],
         "others": [verses in another reciter's voice]}
"""
import csv
import json
import sys

RECITER = 'raad-kurdi'

# mp3quran.net's own time is the right one: the reciter goes back, and the source starts too early.
MP3QURAN = {(2, 4), (5, 31), (5, 32), (8, 31), (11, 83), (11, 84), (19, 56), (20, 90), (28, 10), (28, 60),
            (41, 30), (53, 1), (74, 42), (86, 3), (114, 3)}

# Set by hand.
FIXED = {
    (4, 126): (4151200, 4168100),
    (5, 30): (1189400, 1200220),  # read twice: the second time, followed by 31
    (11, 82): (2022000, 2087460),
    (16, 84): (1768550, 1799000),
    (20, 64): (613420, 628900),  # recorded in a prayer: al-Fatiha is read between 64 and 65
    (20, 65): (674900, 685700),
}

# Left out of the recording, or cut: 4:127, the end of 16:81, 16:82, 16:83 and the end of 17:111.
MISSING = [(4, 127), (16, 81), (16, 82), (16, 83), (17, 111)]

PESHAWA = ('Peshawa Al-Kurdi', 'بيشه وا قادر الكردي')
UNKNOWN = ('', '')
OTHERS = [
    (4, 85, 113, *UNKNOWN), (4, 128, 134, *UNKNOWN),
    (17, 39, 39, *UNKNOWN), (19, 66, 66, *UNKNOWN),
    (5, 1, 11, *PESHAWA), (5, 51, 64, *PESHAWA), (20, 105, 135, *PESHAWA), (60, 6, 6, *PESHAWA),
]


def main(timings, differs, out):
    verses, mp3quran = {}, {}
    with open(timings, encoding='utf-8') as f:
        for r in csv.reader(f):
            if r[0] == RECITER:
                verses.setdefault(int(r[1]), {})[int(r[2])] = (int(r[3]), int(r[4]))
    with open(differs, encoding='utf-8') as f:
        for r in csv.reader(f):
            if r[0] == RECITER:
                mp3quran[int(r[2]), int(r[3])] = (int(r[5]), int(r[6]))

    times, missing, base = [], [], 0
    for s in range(1, 115):
        raw, n, row, before = verses[s], len(verses[s]), [], 0
        for a in range(1, n + 1):
            start, end = raw[a]
            after = raw[a + 1][0] if a < n else end + 250
            # A little air on both sides, never into the next verse.
            start, end = max(start - 100, before), min(end + 250, after)
            if (s, a) in MP3QURAN:
                start, end = mp3quran[s, a]
            if (s, a) in FIXED:
                start, end = FIXED[s, a]
            if (s, a) in MISSING:
                missing.append(base + a)
                start = end = before
            start = max(start, before)
            assert end > start or (s, a) in MISSING, (s, a, start, end)
            row += [start, end]
            before = end
        times.append(row)
        base += n
    assert base == 6236
    others = [dict(zip(('surah', 'from', 'to', 'en', 'ar'), o)) for o in OTHERS]
    with open(out, 'w', encoding='utf-8') as f:
        json.dump({'times': times, 'missing': missing, 'others': others}, f, ensure_ascii=False, separators=(',', ':'))


if __name__ == '__main__':
    main(*sys.argv[1:4])
