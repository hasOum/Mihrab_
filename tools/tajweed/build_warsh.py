"""Builds assets/quran/warsh_tajweed.json: where each tajweed colour falls in the app's own Warsh text.

The rules come from quranic-phonemizer (MIT, github.com/QUD-Technologies/quranic-phonemizer), which reads Warsh by the
way of al-Azraq, verse by verse, stopping at the end of each. Where several ways of reading are transmitted it uses its
default. Its text is almost the app's; each rule is carried over character by character and the app's text never changes.

Same output as build.py. Takes about two minutes. Usage:
  pip install quranic-phonemizer==3.0.5 uharfbuzz
  python3 tools/tajweed/build_warsh.py assets/quran/warsh.json assets/fonts/KFGQPC-Warsh.ttf assets/quran/warsh_tajweed.json
"""
import json
import sys
from difflib import SequenceMatcher
from multiprocessing import Pool

from build import DAMMA, DAMMATAN, FATHA, FATHATAN, KASRA, KASRATAN, SMALL_LETTERS, SMALL_MEEM, Shapes, bases, end_of, is_letter, ranges, write

RULES = ['madd_6', 'madd_46', 'madd_246', 'madd_2', 'ghunnah', 'silent', 'heavy_ra_lam', 'qalqalah']
TANWEEN = FATHATAN + DAMMATAN + KASRATAN

# Al-Azraq reads the madd before a hamza, joined or separate, as long as the necessary one.
MADDS = {
    'madd_lazim': 'madd_6',
    'madd_muttasil': 'madd_6',
    'madd_munfasil': 'madd_6',
    'madd_mim_al_jam': 'madd_6',
    'madd_leen_mahmuz': 'madd_46',
    'madd_badal': 'madd_246',
    'madd_arid_lissukun': 'madd_246',
    'madd_leen': 'madd_246',
}
MERGED = {'idgham_bi_ghunnah', 'idgham_bila_ghunnah', 'idgham_shafawi', 'idgham_mutamathilayn', 'idgham_mutaqaribayn',
          'idgham_mutajanisayn_kamil'}
NASAL = {'ghunnah_mushaddadah', 'ikhfaa', 'ikhfaa_shafawi', 'idgham_bi_ghunnah', 'idgham_shafawi'}

_reader = None


def analyse(verse):
    """(text, [(rule, [ranges])], [(ranges before, ranges after)], [ranges of letters no one says])"""
    global _reader
    if _reader is None:
        from quranic_phonemizer import Phonemizer
        _reader = Phonemizer(riwayah='warsh')
    result = _reader.analyse('%d:%d' % verse)
    source = result.source()
    units = {u.id: u for u in source.units}
    rule = {o.id: o.rule_id.value for o in result.rule_occurrences}

    def where(ids):
        return [r for i in ids for r in units[i].ranges]

    return (
        source.text,
        [(rule[p.rule_occurrence_id], where(p.unit_ids)) for p in source.rule_placements],
        [(where(m.before_unit_ids), where(m.after_unit_ids)) for m in source.merger_placements],
        [r for u in source.units if u.silence is not None and rule.get(u.silence) is None for r in u.ranges],
    )


def is_allah(text, lam):
    """The doubled lam of the name of Allah: heavy or light in every riwayah, so it keeps the usual ink."""
    after = [text[i] for i in bases(text) if i > lam][:2]
    return after[:1] == ['ه'] and after[1:] != ['و']


def plain_badal(text, i):
    """The long vowels after a hamza that al-Azraq does not lengthen, though the reader files them under badal:
    after a consonant without a vowel (al-qur'an, mas'ula), Isra'il, and the forms of yu'akhidh."""
    start = text.rfind(' ', 0, i) + 1
    word = text[start:].split(' ')[0]
    if 'إِسْرَآءِيل' in word or 'وَ۬اخِذ' in word:
        return True
    hamza = max((k for k in range(start, i) if text[k] in 'ءأؤإئ\u0654'), default=None)
    if hamza is None:
        return False
    letters = [k for k in bases(text) if start <= k < hamza]
    return bool(letters) and '\u0652' in text[letters[-1]:hamza] and text[letters[-1]] not in 'وي'


def paint(text, rules, mergers, unsaid):
    colour = [None] * len(text)

    def fill(spans, group):
        for a, b in spans:
            if is_letter(text[a]):
                b = max(b, end_of(text, a))
            elif text[a] in FATHA + DAMMA + KASRA and any(is_letter(c) or c in SMALL_LETTERS for c in text[a:b]):
                a += 1  # the vowel before a madd belongs to the letter it is on
            for i in range(a, b):
                if text[i] not in ' \u00a0\u0640':
                    colour[i] = group

    def spans_of(*names):
        return [s for name, spans in rules if name in names for s in spans]

    # Heavy ra, and the lam Warsh makes heavy after sad, tah and zah.
    for a, b in spans_of('tafkheem'):
        if text[a] == 'ر' or text[a] == 'ل' and not is_allah(text, a):
            fill([(a, b)], 'heavy_ra_lam')
    fill(spans_of('qalqala_sughra', 'qalqala_kubra', 'qalqala_akbar'), 'qalqalah')

    # Not pronounced. The alif that carries a tanween keeps its ink, like in Hafs.
    fill([(a, b) for a, b in unsaid if text[a] not in SMALL_MEEM and not any(c in TANWEEN for c in text[max(0, a - 1):end_of(text, a)])], 'silent')
    fill(spans_of('hamza_wasl_silent'), 'silent')
    for a, _ in spans_of('lam_shamsiyyah'):
        lam = a - 1
        if text[lam] == 'ل' and not (text[a] == 'ل' and is_allah(text, a)):
            colour[lam] = 'silent'
    merged_into = {tuple(s) for s in spans_of(*MERGED)}
    for before, after in mergers:
        if any(tuple(s) in merged_into for s in after):
            fill(before, 'silent')

    # The nasal sound, on the letter that carries it.
    fill(spans_of(*NASAL), 'ghunnah')
    for a, b in spans_of('iqlab'):
        for i in range(a, max(b, end_of(text, a))):
            if text[i] in SMALL_MEEM:
                colour[i] = 'ghunnah'
            elif text[i] == 'ن':
                colour[i] = 'silent'

    # Madds. The plain one is coloured only where a small letter stands for it, not at the end of a word.
    short = [s for s in spans_of('madd_badal') if plain_badal(text, s[0])]
    for a, b in spans_of('madd_tabii', 'madd_silah', 'madd_yaa_zawaid') + short:
        for i in range(a, b):
            if text[i] in SMALL_LETTERS and not (text[i] == '\u0670' and not text[end_of(text, i):end_of(text, i) + 1].strip(' \u06d6')):
                colour[i] = 'madd_2'
    for group in ('madd_246', 'madd_46', 'madd_6'):
        long = [s for m, g in MADDS.items() if g == group for s in spans_of(m) if m != 'madd_badal' or s not in short]
        fill(long, group)
    return colour


def carry(colour, src, dst):
    """The colours of src on the same characters of dst."""
    if dst.startswith(src):
        return colour + [None] * (len(dst) - len(src))
    out = [None] * len(dst)
    for a, b, n in SequenceMatcher(None, src, dst, autojunk=False).get_matching_blocks():
        out[b:b + n] = colour[a:a + n]
    return out


def main(warsh_path, font_path, out_path):
    with open(warsh_path, encoding='utf-8') as f:
        warsh = json.load(f)
    with Pool() as pool:
        verses = pool.map(analyse, [(s, a) for s, a, *_ in warsh], chunksize=40)
    # The app shows coloured Warsh without the font's optional joined pairs (yeh-noon, lam-alif...), which hold two colours.
    shapes = Shapes(font_path, {'liga': False})
    out = []
    for (_, _, _, text), (src, *notes) in zip(warsh, verses):
        colours = carry(paint(src, *notes), src, text)
        shapes.one_colour_each(text, colours)
        out.append(ranges(colours, RULES))
    write(out_path, RULES, out)


if __name__ == '__main__':
    main(*sys.argv[1:4])
