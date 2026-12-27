import 'dart:convert';
import 'dart:io';

import 'package:as_tarteel/data/quran.dart';
import 'package:as_tarteel/l10n/gen/app_localizations.dart';
import 'package:as_tarteel/services/quran_text.dart';
import 'package:as_tarteel/widgets/verse_audio.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final raad = QuranText.reciter(Riwayah.hafs, 'ar.kurdi');

  test('every Hafs verse has its place in the surah recordings, in order and without overlap', () {
    final data = jsonDecode(File(raad.times!).readAsStringSync()) as Map;
    final times = data['times'] as List;
    final missing = (data['missing'] as List).cast<int>();
    var id = 0;
    expect(times.length, 114);
    for (var s = 1; s <= 114; s++) {
      final ms = (times[s - 1] as List).cast<int>();
      expect(ms.length, 2 * Quran.ayahCount(Riwayah.hafs, s), reason: 'verses of surah $s');
      for (var i = 0; i < ms.length; i += 2) {
        id++;
        if (!missing.contains(id)) expect(ms[i + 1] - ms[i], greaterThan(700), reason: 'surah $s verse ${i ~/ 2 + 1}');
        if (i > 0) expect(ms[i], greaterThanOrEqualTo(ms[i - 1]), reason: 'surah $s verse ${i ~/ 2 + 1}');
      }
    }
  });

  test('a verse plays its part of the surah; the other reciters keep a file for each verse', () async {
    // 2:1 is the 8th verse; 114:6 the last.
    final first = await QuranText.verseAudio(raad, 8);
    expect(first.url, 'https://cdn.mp3quran.net/audio/raad-kurdi/r1/002.mp3');
    expect(first.end!, greaterThan(first.start!));
    expect((await QuranText.verseAudio(raad, 6236)).url, endsWith('/114.mp3'));
    expect(await verseSource(raad, 8), isA<ClippingAudioSource>());

    final alafasy = QuranText.reciter(Riwayah.hafs, null);
    final whole = await QuranText.verseAudio(alafasy, 8);
    expect((whole.url, whole.start), ('https://cdn.islamic.network/quran/audio/128/ar.alafasy/8.mp3', null));
    expect(await verseSource(alafasy, 8), isA<UriAudioSource>());
  });

  test('a page says which verses are in another voice', () async {
    final page = Quran.startPage(Riwayah.hafs, 5);
    final notes = await QuranText.otherVoices(raad, page);
    expect([for (final o in notes) (o.surah, o.from, o.nameEn)], [(5, 1, 'Peshawa Al-Kurdi')]);
    expect(await QuranText.otherVoices(raad, 1), isEmpty);
    // 16:81 to 83 are cut in the recording: Alafasy's verses are played instead.
    final nahl = (await QuranText.all(Riwayah.hafs)).firstWhere((a) => a.surah == 16 && a.number == 82);
    expect((await QuranText.verseAudio(raad, nahl.id)).url, contains('ar.alafasy/${nahl.id}.mp3'));
    expect([for (final o in await QuranText.otherVoices(raad, nahl.page)) (o.surah, o.from, o.to, o.nameEn)], [(16, 81, 83, 'Mishary Alafasy')]);
    expect(await QuranText.otherVoices(QuranText.hafsReciters.first, page), isEmpty);
  });

  for (final (lang, known, unknown) in [
    ('en', 'Al-Maaida 1-2: in the voice of Peshawa Al-Kurdi.', 'in the voice of another reciter.'),
    ('ar', 'بصوت بيشه وا قادر الكردي.', 'بصوت قارئ آخر.'),
  ]) {
    testWidgets('the note under the reciter ($lang)', (tester) async {
      Future<void> note(int page) async {
        await tester.runAsync(() => QuranText.otherVoices(raad, page));
        await tester.pumpWidget(MaterialApp(
          locale: Locale(lang),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: OtherVoiceNote(reciter: raad, page: page)),
        ));
        await tester.pumpAndSettle();
      }

      await note(Quran.startPage(Riwayah.hafs, 5));
      expect(find.textContaining(known), findsOneWidget);
      await note(93); // surah 4, verses 92 to 94
      expect(find.textContaining(unknown), findsOneWidget);
      await note(1);
      expect(find.byType(Text), findsNothing);
    });
  }
}
