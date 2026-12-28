// Tajweed colours: where they fall in the Hafs text, and how the mushaf shows them.
import 'package:as_tarteel/data/quran.dart';
import 'package:as_tarteel/dev/preview_main.dart' show MemoryRepo;
import 'package:as_tarteel/l10n/gen/app_localizations.dart';
import 'package:as_tarteel/models/models.dart';
import 'package:as_tarteel/screens/mushaf_screen.dart';
import 'package:as_tarteel/services/quran_text.dart';
import 'package:as_tarteel/state/app_state.dart';
import 'package:as_tarteel/state/prefs.dart';
import 'package:as_tarteel/theme.dart';
import 'package:as_tarteel/widgets/tajweed.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('data', () {
    late TajweedMarks marks;
    late List<Ayah> ayahs;
    setUpAll(() async {
      marks = await QuranText.tajweed(Riwayah.hafs);
      ayahs = await QuranText.all(Riwayah.hafs);
    });

    List<(String, String)> coloured(int surah, int number) =>
        [for (final r in marks.runs(ayahs.firstWhere((a) => a.surah == surah && a.number == number))) if (r.$1.isNotEmpty) r];

    test('the coloured text is exactly the King Fahd text, for every verse', () {
      expect(marks.length, ayahs.length);
      expect(kTajweedColors.keys, containsAll(marks.rules));
      for (final a in ayahs) {
        expect(marks.runs(a).map((r) => r.$2).join(), a.text);
      }
    });

    test('madds by length', () {
      expect(coloured(1, 7), containsAll([('madd_6', 'ا\u0653'), ('madd_246', 'ي')])); // walad-dallin
      expect(coloured(2, 1), [('madd_6', 'لٓمٓ')]);
      expect(coloured(40, 1), [('madd_6', 'مٓ')]);
      expect(coloured(2, 4), contains(('madd_45', 'ا\u0653')));
    });

    test('noon, tanween, iqlab and merged letters', () {
      expect(coloured(2, 27), containsAllInOrder([('silent', 'ن'), ('ghunnah', 'ۢ')])); // min ba'd
      expect(coloured(2, 10), contains(('ghunnah', 'ۢ'))); // alimun bima
      expect(coloured(2, 48), contains(('silent', 'ٗ'))); // shay'an wa
      expect(coloured(3, 41), contains(('silent', 'ر'))); // wadhkur rabbaka
    });

    test('heavy and light ra', () {
      bool heavy(int surah, int number, String from) {
        final a = ayahs.firstWhere((a) => a.surah == surah && a.number == number);
        final at = a.text.indexOf('ر', a.text.indexOf(from));
        var end = 0;
        for (final (rule, text) in marks.runs(a)) {
          end += text.length;
          if (at < end) return rule == 'heavy_ra';
        }
        return false;
      }

      expect(heavy(1, 2, 'رَب'), isTrue);
      expect(heavy(6, 7, 'قِرۡطَاس'), isTrue);
      expect(heavy(89, 14, 'مِرۡصَاد'), isTrue);
      expect(heavy(89, 28, 'ٱرۡجِع'), isTrue);
      expect(heavy(97, 1, 'قَدۡر'), isTrue);
      expect(heavy(10, 1, 'الٓر'), isTrue);
      expect(heavy(1, 7, 'غَيۡر'), isFalse);
      expect(heavy(2, 6, 'تُنذِرۡ'), isFalse);
      expect(heavy(2, 49, 'فِرۡعَوۡن'), isFalse);
      expect(heavy(11, 41, 'مَجۡر'), isFalse);
      expect(heavy(89, 5, 'حِجۡر'), isFalse);
      expect(heavy(2, 20, 'قَدِير'), isFalse);
    });
  });

  group('Warsh', () {
    late TajweedMarks marks;
    late List<Ayah> ayahs;
    setUpAll(() async {
      marks = await QuranText.tajweed(Riwayah.warsh);
      ayahs = await QuranText.all(Riwayah.warsh);
    });

    List<(String, String)> coloured(int surah, int number) =>
        [for (final r in marks.runs(ayahs.firstWhere((a) => a.surah == surah && a.number == number))) if (r.$1.isNotEmpty) r];

    test('the coloured text is exactly the King Fahd text, for every verse', () {
      expect(marks.length, ayahs.length);
      expect(kTajweedColors.keys, containsAll(marks.rules));
      for (final a in ayahs) {
        expect(marks.runs(a).map((r) => r.$2).join(), a.text);
      }
    });

    test('the rules of al-Azraq', () {
      expect(coloured(2, 5), containsAll([('madd_6', 'ا\u0653'), ('madd_6', 'ۥ\u0653')])); // sawa'un, 'alayhimu
      expect(coloured(2, 30).first, ('madd_246', 'ا')); // adam: badal
      expect(coloured(20, 1).map((r) => r.$1), isNot(contains('madd_246'))); // al-qur'an: no badal
      expect(coloured(2, 2), contains(('heavy_ra_lam', 'لَ'))); // as-salah
      expect(coloured(112, 1), [('silent', 'اَ۬'), ('qalqalah', 'دٌ')]); // the lam of Allah keeps its ink
    });
  });

  group('mushaf', () {
    Future<void> pump(WidgetTester tester, {Riwayah riwayah = Riwayah.hafs, Map<String, Object> saved = const {}}) async {
      SharedPreferences.setMockInitialValues(saved);
      await tester.binding.setSurfaceSize(const Size(400, 1200));
      final s = AppState(uid: 't', repo: MemoryRepo(plan: Plan(riwayah: riwayah, start: DateTime(2026), reviewPages: const [], newPages: const [1])));
      await tester.runAsync(() async {
        await QuranText.page(riwayah, 1);
        if (QuranText.hasTajweed(riwayah)) await QuranText.tajweed(riwayah);
      });
      await tester.pumpWidget(MultiProvider(
        providers: [ChangeNotifierProvider.value(value: s), ChangeNotifierProvider(create: (_) => Prefs())],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: MushafScreen()),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('Hafs opens in colour, with its key, and the switch turns it off', (tester) async {
      await pump(tester);
      expect(find.byType(TajweedKey), findsOneWidget);
      await tester.ensureVisible(find.byType(TajweedKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TajweedKey));
      await tester.pumpAndSettle();
      expect(find.text('Madd lazim: always 6'), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.byType(TajweedKey), findsNothing);
    });

    testWidgets('an earlier choice to switch the colours off is kept', (tester) async {
      await pump(tester, saved: {'tajweed': false});
      expect(find.byType(TajweedKey), findsNothing);
    });

    testWidgets('Warsh has its own key', (tester) async {
      await pump(tester, riwayah: Riwayah.warsh);
      expect(find.byType(TajweedKey), findsOneWidget);
      expect(find.text('Madd, 4 or 6'), findsOneWidget);
      expect(find.text('Heavy ra and lam'), findsOneWidget);
    });

    // The Warsh font writes fa and qaf as the Warsh verses do; the other fonts do not.
    testWidgets('surah names on Warsh pages use the font of the verses', (tester) async {
      List<String?> fonts() => [
            for (final w in tester.widgetList<Text>(find.byType(Text)))
              if (w.data == 'سورة الفاتحة' || w.data == 'الفاتحة') w.style?.fontFamily
          ];
      await pump(tester, riwayah: Riwayah.warsh);
      expect(fonts(), ['KFGQPCWarsh', 'KFGQPCWarsh']);
      await pump(tester, riwayah: Riwayah.qalun);
      expect(fonts(), isNot(contains('KFGQPCWarsh')));
    });

    testWidgets('Qalun has no colours and no switch', (tester) async {
      await pump(tester, riwayah: Riwayah.qalun);
      expect(find.byType(TajweedKey), findsNothing);
      expect(find.byType(Switch), findsNothing);
    });
  });
}
