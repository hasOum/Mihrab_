import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../data/quran.dart';

class Ayah {
  final int id; // position in the riwayah's text, 1-based (Hafs: 1..6236, the usual global number)
  final int surah;
  final int number; // number in surah, in this riwayah's count
  final int page;
  final String text; // KFGQPC text, ends with its verse-number mark
  const Ayah(this.id, this.surah, this.number, this.page, this.text);
}

class Reciter {
  final String id;
  final String nameEn;
  final String nameAr;
  final String url; // verse audio: {id} = global verse number; surah audio: {s} = 3-digit surah
  final String? times; // surah audio played verse by verse: the asset that says where each verse is
  const Reciter(this.id, this.nameEn, this.nameAr, this.url, {this.times});
}

/// Where a verse's audio is: a whole file, or the part from [start] to [end] of a surah's recording.
class VerseAudio {
  final String url;
  final Duration? start;
  final Duration? end;
  const VerseAudio(this.url, [this.start, this.end]);
}

/// Verses of one surah that are heard in another reciter's voice. The names are empty when it isn't known whose.
class OtherVoice {
  final int surah;
  final int from;
  final int to;
  final String nameEn;
  final String nameAr;
  const OtherVoice(this.surah, this.from, this.to, this.nameEn, this.nameAr);
}

/// Each Hafs verse's place in a reciter's surahs: (surah, start, end) in milliseconds.
typedef _Times = ({List<(int, int, int)> verses, Set<int> missing, List<OtherVoice> others});

/// A verse of the Hafs text split into tajweed-coloured runs: (rule, text); rule '' is plain.
class TajweedAyah {
  final int id;
  final int surah;
  final int number;
  final List<(String, String)> runs;
  const TajweedAyah(this.id, this.surah, this.number, this.runs);
}

/// Quran text bundled with the app (King Fahd Complex data), for Hafs, Warsh and Qalun,
/// and the Hafs text with tajweed colours (Tanzil text + github.com/cpfair/quran-tajweed, CC BY 4.0).
class QuranText {
  static Map<int, List<TajweedAyah>>? _tajweed;

  /// Tajweed-coloured verses of a Hafs page (same page layout as the KFGQPC Hafs text).
  static Future<List<TajweedAyah>> tajweedPage(int page) async {
    if (_tajweed == null) {
      await QuranText.page(Riwayah.hafs, page); // loads the Hafs page index
      final pageOf = <int, int>{};
      for (final e in _byPage[Riwayah.hafs]!.entries) {
        for (final a in e.value) {
          pageOf[a.id] = e.key;
        }
      }
      final raw = jsonDecode(await rootBundle.loadString('assets/quran/hafs_tajweed.json')) as Map<String, dynamic>;
      final rules = (raw['rules'] as List).cast<String>();
      final out = <int, List<TajweedAyah>>{};
      final list = raw['ayahs'] as List;
      for (var i = 0; i < list.length; i++) {
        final a = list[i] as List;
        final runs = [for (final r in a[2] as List) (rules[(r as List)[0] as int], r[1] as String)];
        (out[pageOf[i + 1] ?? 1] ??= []).add(TajweedAyah(i + 1, a[0] as int, a[1] as int, runs));
      }
      _tajweed = out;
    }
    return _tajweed![page] ?? const [];
  }

  static final Map<Riwayah, Map<int, List<Ayah>>> _byPage = {};

  static String fontFamily(Riwayah r) => switch (r) {
        Riwayah.hafs => 'KFGQPCHafs',
        Riwayah.warsh => 'KFGQPCWarsh',
        Riwayah.qalun => 'KFGQPCQalun',
      };

  static Future<List<Ayah>> page(Riwayah r, int page) async {
    final data = _byPage[r] ??= await _load(r);
    return data[page] ?? const [];
  }

  /// Every verse of the riwayah, in order.
  static Future<List<Ayah>> all(Riwayah r) async => [for (final p in (_byPage[r] ??= await _load(r)).values) ...p];

  static Future<Map<int, List<Ayah>>> _load(Riwayah r) async {
    final raw = await rootBundle.loadString('assets/quran/${riwayahCode(r)}.json');
    final list = jsonDecode(raw) as List;
    final out = <int, List<Ayah>>{};
    for (var i = 0; i < list.length; i++) {
      final a = list[i] as List;
      final ayah = Ayah(i + 1, a[0] as int, a[1] as int, a[2] as int, a[3] as String);
      (out[ayah.page] ??= []).add(ayah);
    }
    return out;
  }

  // Hafs: verse by verse (cdn.islamic.network has a file for each verse, numbered 1..6236).
  static const hafsReciters = [
    Reciter('ar.alafasy', 'Mishary Alafasy', 'مشاري العفاسي', 'https://cdn.islamic.network/quran/audio/128/ar.alafasy/{id}.mp3'),
    Reciter('ar.husary', 'Mahmoud Khalil Al-Husary', 'محمود خليل الحصري', 'https://cdn.islamic.network/quran/audio/128/ar.husary/{id}.mp3'),
    Reciter('ar.minshawi', 'Muhammad Siddiq Al-Minshawi', 'محمد صديق المنشاوي', 'https://cdn.islamic.network/quran/audio/128/ar.minshawi/{id}.mp3'),
    // Whole surahs (mp3quran.net), cut into verses by the times in the asset (tools/quran/build_times.py).
    Reciter('ar.kurdi', 'Raad Al-Kurdi', 'رعد محمد الكردي', 'https://cdn.mp3quran.net/audio/raad-kurdi/r1/{s}.mp3',
        times: 'assets/quran/raad_kurdi_times.json'),
  ];

  // Warsh: whole surahs (cdn.mp3quran.net). Verse-by-verse Warsh audio follows Hafs numbering,
  // which doesn't match Warsh's verse count, so the app plays the full surah.
  static const warshReciters = [
    Reciter('w.husary', 'Mahmoud Khalil Al-Husary (Warsh)', 'محمود خليل الحصري (ورش)', 'https://cdn.mp3quran.net/audio/mahmoud-husary/r3/{s}.mp3'),
    Reciter('w.benkirane', 'Abdelmoujib Benkirane', 'عبد المجيب بنكيران', 'https://cdn.mp3quran.net/audio/abdelmoujib-benkirane/r1/{s}.mp3'),
    Reciter('w.kouchi', 'Laayoun El Kouchi', 'العيون الكوشي', 'https://cdn.mp3quran.net/audio/laayoun-kouchi/r1/{s}.mp3'),
    Reciter('w.dosari', 'Ibrahim Al-Dosari (Warsh)', 'إبراهيم الدوسري (ورش)', 'https://cdn.mp3quran.net/audio/ibrahim-dosari/r1/{s}.mp3'),
    Reciter('w.jazairi', 'Yassine Al-Jazairi', 'ياسين الجزائري', 'https://cdn.mp3quran.net/audio/yassen-jazairi/r1/{s}.mp3'),
  ];

  // Qalun: whole surahs, like Warsh (the "Rewayat Qalon A'n Nafi'" recordings of mp3quran.net).
  static const qalunReciters = [
    Reciter('q.husary', 'Mahmoud Khalil Al-Husary (Qalun)', 'محمود خليل الحصري (قالون)', 'https://cdn.mp3quran.net/audio/mahmoud-husary/r5/{s}.mp3'),
    Reciter('q.hudhaifi', 'Ali Al-Hudhaifi (Qalun)', 'علي الحذيفي (قالون)', 'https://cdn.mp3quran.net/audio/ali-hudhaifi/r2/{s}.mp3'),
    Reciter('q.dokali', 'Al-Dokali Mohammad Al-Alim', 'الدوكالي محمد العالم', 'https://cdn.mp3quran.net/audio/dokali-alim/r1/{s}.mp3'),
    Reciter('q.tarabulsi', 'Ahmad Al-Tarabulsi', 'أحمد الطرابلسي', 'https://cdn.mp3quran.net/audio/ahmad-tarabulsi/r1/{s}.mp3'),
    Reciter('q.abusnaina', 'Muhammad Abu Sneina', 'محمد أبو سنينة', 'https://cdn.mp3quran.net/audio/muhammad-abusnaina/r1/{s}.mp3'),
    Reciter('q.kshidan', 'Ibrahim Kshidan', 'إبراهيم كشيدان', 'https://cdn.mp3quran.net/audio/ibrahim-kshidan/r1/{s}.mp3'),
  ];

  static List<Reciter> reciters(Riwayah r) => switch (r) {
        Riwayah.hafs => hafsReciters,
        Riwayah.warsh => warshReciters,
        Riwayah.qalun => qalunReciters,
      };

  static Reciter reciter(Riwayah r, String? id) =>
      reciters(r).firstWhere((x) => x.id == id, orElse: () => reciters(r).first);

  static final Map<String, _Times> _times = {};

  static Future<_Times> _loadTimes(String asset) async {
    final cached = _times[asset];
    if (cached != null) return cached;
    final raw = jsonDecode(await rootBundle.loadString(asset)) as Map<String, dynamic>;
    final verses = <(int, int, int)>[]; // surah, start and end in milliseconds
    for (final (i, surah) in (raw['times'] as List).indexed) {
      final ms = (surah as List).cast<int>();
      for (var k = 0; k < ms.length; k += 2) {
        verses.add((i + 1, ms[k], ms[k + 1]));
      }
    }
    final others = [
      for (final o in (raw['others'] as List).cast<Map<String, dynamic>>())
        OtherVoice(o['surah'] as int, o['from'] as int, o['to'] as int, o['en'] as String, o['ar'] as String),
    ];
    return _times[asset] = (verses: verses, missing: {...(raw['missing'] as List).cast<int>()}, others: others);
  }

  /// The audio of the verse [id] (its position in the Hafs text).
  static Future<VerseAudio> verseAudio(Reciter rc, int id) async {
    if (rc.times == null) return VerseAudio(rc.url.replaceAll('{id}', '$id'));
    final times = await _loadTimes(rc.times!);
    if (times.missing.contains(id)) return verseAudio(hafsReciters.first, id); // not whole in the recording
    final (surah, start, end) = times.verses[id - 1];
    return VerseAudio(surahUrl(rc, surah), Duration(milliseconds: start), Duration(milliseconds: end));
  }

  /// The verses of a Hafs page that are heard in another voice than [rc]'s: his published recording has them
  /// so, or lacks them.
  static Future<List<OtherVoice>> otherVoices(Reciter rc, int page) async {
    if (rc.times == null) return const [];
    final ayahs = await QuranText.page(Riwayah.hafs, page);
    final times = await _loadTimes(rc.times!);
    final out = <OtherVoice>[];
    for (final o in times.others) {
      final here = [for (final a in ayahs) if (a.surah == o.surah && a.number >= o.from && a.number <= o.to) a.number];
      if (here.isNotEmpty) out.add(OtherVoice(o.surah, here.first, here.last, o.nameEn, o.nameAr));
    }
    final stand = hafsReciters.first;
    for (final a in ayahs.where((a) => times.missing.contains(a.id))) {
      final last = out.lastOrNull;
      final joins = last != null && last.surah == a.surah && last.to == a.number - 1 && last.nameEn == stand.nameEn;
      if (joins) out.removeLast();
      out.add(OtherVoice(a.surah, joins ? last.from : a.number, a.number, stand.nameEn, stand.nameAr));
    }
    return out;
  }

  static String surahUrl(Reciter rc, int surah) => rc.url.replaceAll('{s}', surah.toString().padLeft(3, '0'));
}
