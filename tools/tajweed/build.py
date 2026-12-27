"""Builds assets/quran/hafs_tajweed.json: where each tajweed colour falls in the app's own Hafs text (assets/quran/hafs.json).

Inputs (downloaded by .github/workflows/tajweed-data.yml):
  quran-uthmani.txt                         Tanzil text the annotations were made for (tanzil.net)
  tajweed.hafs.uthmani-pause-sajdah.json    github.com/cpfair/quran-tajweed (CC BY 4.0)
  assets/quran/hafs.json                    King Fahd Complex text shown in the app
  assets/fonts/KFGQPC-Hafs.ttf              its font

The two texts spell the same letters with a few different marks, so each rule is carried over letter by letter:
a letter is matched to the same letter, a mark to the mark in the same place. The text itself is never changed.
The heavy ra (tafkhim) is not in the annotations: it is worked out here from the vowels (see heavy_ra).

Output: {"rules": [names], "ayahs": [[start, end, ruleIndex, start, end, ruleIndex, ...], ...]}, one list per verse
in the order of hafs.json, offsets counted in characters of its text, ranges sorted and never overlapping.

Usage (needs uharfbuzz): python3 tools/tajweed/build.py quran-uthmani.txt tajweed.json assets/quran/hafs.json \\
    assets/fonts/KFGQPC-Hafs.ttf assets/quran/hafs_tajweed.json
"""
import json
import sys
from difflib import SequenceMatcher

import uharfbuzz as hb

# The colour groups, in the order of the key shown in the app.
RULES = ['madd_6', 'madd_45', 'madd_246', 'madd_2', 'ghunnah', 'silent', 'heavy_ra', 'qalqalah']

FATHA, DAMMA, KASRA, SHADDA = '\u064e', '\u064f', '\u0650', '\u0651'
# King Fahd text: each tanween has a stacked shape and an open one (before idgham and ikhfa).
FATHATAN, DAMMATAN, KASRATAN = '\u064b\u0657', '\u064c\u065e', '\u064d\u0656'
TANWEEN = FATHATAN + DAMMATAN + KASRATAN
SUKUN = '\u06e1'
SMALL_MEEM = '\u06e2\u06ed'
SMALL_LETTERS = '\u0670\u06e5\u06e6\u06e7\u06e8'  # dagger alif, small waw, yeh, high yeh, high noon
ISTILA = 'خصضغطقظ'


def is_letter(c):
    return '\u0621' <= c <= '\u063a' or '\u0641' <= c <= '\u064a' or c == '\u0671'


def is_base(c):
    """A letter, written full size or small: what the two texts have in common."""
    return is_letter(c) or c in SMALL_LETTERS


def same(c):
    return {'ي': 'ى', 'أ': 'ا', 'ئ': 'ى', 'ؤ': 'و', '\u06e7': '\u06e6'}.get(c, c)


def bases(text):
    return [i for i, c in enumerate(text) if is_base(c)]


def without_basmala(text, notes, basmala):
    """The source writes the basmala in front of the first verse of a surah; the app shows it apart."""
    at, opening = bases(text), [same(basmala[i]) for i in bases(basmala)]
    n = len(opening)
    if len(at) <= n or [same(text[i]) for i in at[:n]] != opening:
        return text, notes
    cut = at[n]
    return text[cut:], [dict(x, start=x['start'] - cut, end=x['end'] - cut) for x in notes if x['start'] >= cut]


def match(src, dst):
    """Index of each base of src -> index of the same base in dst."""
    a, b = bases(src), bases(dst)
    x, y = ''.join(same(src[i]) for i in a), ''.join(same(dst[i]) for i in b)
    out = {}
    for op, i, j, k, l in SequenceMatcher(None, x, y, autojunk=False).get_opcodes():
        if op == 'equal' or (op == 'replace' and j - i == l - k):
            out.update(zip(a[i:j], b[k:l]))
    return out


def end_of(text, i):
    """End of the letter at i with the marks written on it (small letters stand alone)."""
    j = i + 1
    while j < len(text) and not is_base(text[j]) and text[j] not in ' \u00a0\u0640' and not '\u06d6' <= text[j] <= '\u06dc':
        j += 1
    return j


def marks_after(text, i):
    return text[i + 1:end_of(text, i)]


def heavy_ra(text):
    """Indexes of every ra read with tafkhim (Hafs, by the way of ash-Shatibiyyah), stopping at the end of the verse.

    Heavy: with fatha or damma; without a vowel after fatha or damma, after the passing kasra of a connecting alif,
    or before a letter of isti'la in the same word that has no kasra. Light: with kasra; otherwise after kasra or ya.
    """
    out = []
    letters = [i for i in bases(text) if is_letter(text[i])]
    for n, i in enumerate(letters):
        if text[i] != 'ر':
            continue
        marks = marks_after(text, i)
        last = n == len(letters) - 1
        if any(c in marks for c in FATHA + FATHATAN):
            # At the end of a verse a fatha is dropped too, but tanween with fatha is read as an alif and stays.
            if not last or any(c in marks for c in FATHATAN):
                out.append(i)
                continue
        elif any(c in marks for c in DAMMA + DAMMATAN):
            if not last:
                out.append(i)
                continue
        elif any(c in marks for c in KASRA + KASRATAN) and not last:
            continue
        elif SUKUN not in marks and not last:
            # The letter's name at the start of a surah (alif lam ra) is heavy; the one ra with imalah (11:41) is light.
            if '\u06ea' not in marks:
                out.append(i)
            continue
        # From here the ra has no vowel (or loses it at the end of the verse): what comes before decides.
        k = n - 1
        if last and SUKUN not in marks:
            if text[letters[k]] in 'يى' and SUKUN in marks_after(text, letters[k]):
                continue  # khayr
            if text[letters[k]] in 'يى' and not marks_after(text, letters[k]):
                continue  # khabir
            if SUKUN in marks_after(text, letters[k]):
                k -= 1  # al-fajr, hijr: the vowel before the silent letter
        before = marks_after(text, letters[k])
        if text[letters[k]] == '\u0671':
            out.append(i)  # irji'u: a passing kasra
        elif KASRA not in before:
            out.append(i)
        elif ' ' in text[letters[k]:i]:
            out.append(i)
        elif n + 1 < len(letters) and ' ' not in text[i:letters[n + 1]] and text[letters[n + 1]] in ISTILA \
                and not any(c in marks_after(text, letters[n + 1]) for c in KASRA + KASRATAN):
            out.append(i)  # qirtas, mirsad, firqah (firqin, 26:63, is read both ways: left light)
    return out


def merged_twins(text):
    """Indexes of letters merged into the same letter after them (idgham mutamathilayn): bare before a shadda."""
    letters = [i for i in bases(text) if is_letter(text[i])]
    return [
        i for i, j in zip(letters, letters[1:])
        if text[i] == text[j] and not marks_after(text, i) and SHADDA in marks_after(text, j)
        and (text[i] != 'ل' or ' ' in text[i:j])  # not the two lams of Allah
    ]


def paint(src, notes, dst):
    """The colour group of every character of dst (None = the usual ink)."""
    to = match(src, dst)
    colour = [None] * len(dst)

    def fill(i, j, rule):
        for x in range(i, j):
            if dst[x] not in ' \u00a0\u0640':
                colour[x] = rule

    def letter(i, rule):
        """The whole letter at index i of src. A tanween is only its marks, on the letter before it."""
        if i in to:
            fill(to[i], end_of(dst, to[i]), rule)

    def before(i):
        """The letter of dst that carries the mark at index i of src."""
        return to[max(k for k in to if k <= i)]

    def marks_from(base):
        """Indexes of the marks up to the next letter, also those of a hamza sitting on a joining line (shay'an)."""
        x = base + 1
        while x < len(dst) and not is_base(dst[x]) and dst[x] != ' ':
            yield x
            x += 1

    def tanween(i, rule):
        for x in marks_from(before(i)):
            if dst[x] in TANWEEN:
                colour[x] = rule

    def iqlab(i):
        """The noon is not heard, the small meem is; the vowel of a tanween keeps its ink."""
        base = before(i)
        if dst[base] == 'ن' and not any(c in marks_after(dst, base) for c in FATHA + DAMMA + KASRA):
            colour[base] = 'silent'
        for x in marks_from(base):
            if dst[x] in SMALL_MEEM:
                colour[x] = 'ghunnah'

    for i in heavy_ra(dst):
        fill(i, end_of(dst, i), 'heavy_ra')
    for i, c in enumerate(dst):
        if c == '\u06e8':
            colour[i] = 'ghunnah'  # the small noon of nunji (21:88), hidden in the jeem
    for i in merged_twins(dst):
        colour[i] = 'silent'
    for note in notes:
        rule, s, e = note['rule'], note['start'], note['end']
        inside = [i for i in range(s, min(e, len(src))) if is_base(src[i])]
        if rule == 'iqlab':
            iqlab(s)
        elif rule in ('ikhfa', 'idghaam_ghunnah', 'idghaam_no_ghunnah'):
            first = 'ghunnah' if rule == 'ikhfa' else 'silent'
            if src[s] == 'ن':
                letter(s, first)
            else:
                tanween(s, first)
            if rule == 'idghaam_ghunnah':
                # the alif written after tanween with fatha is not the letter that is merged into
                letter(inside[-1], 'ghunnah')
        elif rule == 'idghaam_shafawi':
            letter(inside[0], 'silent')
            letter(inside[-1], 'ghunnah')
        elif rule == 'ikhfa_shafawi':
            letter(inside[0], 'ghunnah')
        else:
            group = {
                'ghunnah': 'ghunnah',
                'qalqalah': 'qalqalah',
                'madd_2': 'madd_2',
                'madd_246': 'madd_246',
                'madd_munfasil': 'madd_45',
                'madd_muttasil': 'madd_45',
                'madd_6': 'madd_6',
                'hamzat_wasl': 'silent',
                'lam_shamsiyyah': 'silent',
                'silent': 'silent',
                'idghaam_mutajanisayn': 'silent',
                'idghaam_mutaqaribayn': 'silent',
            }[rule]
            for i in inside:
                letter(i, group)
    return colour


class Shapes:
    """Which letters and marks the mushaf font draws as one joined shape, for example the end of ar-Rahman."""

    def __init__(self, font_path, features=None):
        self.features = features or {}
        with open(font_path, 'rb') as f:
            self.font = hb.Font(hb.Face(f.read()))
        self.known = {}

    def starts(self, word):
        if word not in self.known:
            buf = hb.Buffer()
            buf.add_codepoints([ord(c) for c in word])
            buf.guess_segment_properties()
            buf.cluster_level = hb.BufferClusterLevel.MONOTONE_CHARACTERS
            hb.shape(self.font, buf, self.features)
            self.known[word] = sorted({g.cluster for g in buf.glyph_infos}) + [len(word)]
        return self.known[word]

    def one_colour_each(self, text, colour):
        """A joined shape can only be drawn in one colour (about 250 in the Quran): the nasal sound and the long
        madds are kept, a mark keeps its colour among marks, and anything else goes back to the usual ink."""
        at = 0
        for word in text.split(' '):
            starts = self.starts(word)
            for a, b in zip(starts, starts[1:]):
                a, b = at + a, at + b
                found = set(colour[a:b])
                if len(found) > 1:
                    keep = next((r for r in ('ghunnah', 'madd_6', 'madd_45', 'madd_46') if r in found), None)
                    letters = sum(is_letter(c) for c in text[a:b])
                    if letters > 1:
                        keep = None  # it would colour the wrong letter too
                    elif keep is None and not letters:
                        keep = next(r for r in colour[a:b] if r)
                    colour[a:b] = [keep] * (b - a)
            at += len(word) + 1


def ranges(colours, rules):
    """[start, end, ruleIndex, ...] for the coloured stretches of a verse."""
    flat, start = [], 0
    colours = colours + [None]
    for i in range(1, len(colours)):
        if colours[i] != colours[start]:
            if colours[start]:
                flat += [start, i, rules.index(colours[start])]
            start = i
    return flat


def write(out_path, rules, verses):
    with open(out_path, 'w', encoding='utf-8') as f:
        json.dump({'rules': rules, 'ayahs': verses}, f, separators=(',', ':'))
    found = [r for v in verses for r in v[2::3]]
    print('verses', len(verses), {r: found.count(i) for i, r in enumerate(rules)})


def main(text_path, ann_path, hafs_path, font_path, out_path):
    src = {}
    with open(text_path, encoding='utf-8-sig') as f:
        for line in f:
            line = line.rstrip('\r\n')
            if line and not line.startswith('#'):
                s, a, t = line.split('|', 2)
                src[int(s), int(a)] = t
    assert len(src) == 6236, len(src)
    with open(ann_path, encoding='utf-8') as f:
        notes = {(x['surah'], x['ayah']): x['annotations'] for x in json.load(f)}
    with open(hafs_path, encoding='utf-8') as f:
        hafs = json.load(f)

    shapes = Shapes(font_path)
    out = []
    for s, a, _, text in hafs:
        flat = []
        verse, marks = src[s, a], notes.get((s, a), [])
        if a == 1 and s != 1:
            verse, marks = without_basmala(verse, marks, src[1, 1])
        colours = paint(verse, marks, text)
        shapes.one_colour_each(text, colours)
        out.append(ranges(colours, RULES))
    write(out_path, RULES, out)


if __name__ == '__main__':
    main(*sys.argv[1:6])
