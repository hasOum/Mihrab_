import 'package:material_ui/material_ui.dart';

import '../data/quran.dart';
import '../l10n/gen/app_localizations.dart';

/// Tajweed colours by family, the way printed tajweed mushafs do it: reds for the madds (the longer, the darker),
/// green for the nasal sound, grey for what is not pronounced, blues for the heavy ra and the qalqalah.
/// (light page, dark page) shades; the dark ones are lighter so they stay readable.
const Map<String, (Color, Color)> kTajweedColors = {
  'madd_6': (Color(0xFF8B0F2B), Color(0xFFE0457B)),
  'madd_45': (Color(0xFFE0182D), Color(0xFFFF5C5C)),
  'madd_46': (Color(0xFFE0182D), Color(0xFFFF5C5C)),
  'madd_246': (Color(0xFFE8650A), Color(0xFFFF9A4D)),
  'madd_2': (Color(0xFFB07D00), Color(0xFFE5BE5A)),
  'ghunnah': (Color(0xFF12903A), Color(0xFF4CCB74)),
  'silent': (Color(0xFF8F9296), Color(0xFF85898F)),
  'heavy_ra': (Color(0xFF1F3C9E), Color(0xFF7D9BFF)),
  'heavy_ra_lam': (Color(0xFF1F3C9E), Color(0xFF7D9BFF)),
  'qalqalah': (Color(0xFF0C8FD6), Color(0xFF56C8F5)),
};

/// The colour of a rule on a light or dark page; null (the usual ink) for plain text.
Color? tajweedColor(String rule, Brightness b) {
  final c = kTajweedColors[rule];
  return b == Brightness.dark ? c?.$2 : c?.$1;
}

/// (rule, short name for the key under the page, what it covers)
List<(String, String, String)> tajweedLegend(AppLocalizations t, Riwayah r) {
  final warsh = r == Riwayah.warsh;
  return [
    ('madd_6', t.tjMadd6, warsh ? t.tjMadd6WarshInfo : t.tjMadd6Info),
    if (warsh) ('madd_46', t.tjMadd46, t.tjMadd46Info) else ('madd_45', t.tjMadd45, t.tjMadd45Info),
    ('madd_246', t.tjMadd246, warsh ? t.tjMadd246WarshInfo : t.tjMadd246Info),
    ('madd_2', t.tjMadd2, t.tjMadd2Info),
    ('ghunnah', t.tjGhunnah, t.tjGhunnahInfo),
    ('silent', t.tjSilent, t.tjSilentInfo),
    if (warsh) ('heavy_ra_lam', t.tjHeavyRaLam, t.tjHeavyRaLamInfo) else ('heavy_ra', t.tjHeavyRa, t.tjHeavyRaInfo),
    ('qalqalah', t.tjQalqalah, t.tjQalqalahInfo),
  ];
}

/// The small key at the end of a coloured page, like the one printed under each page. A tap explains the colours.
class TajweedKey extends StatelessWidget {
  const TajweedKey({super.key, required this.riwayah});
  final Riwayah riwayah;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Directionality(
      textDirection: Localizations.localeOf(context).languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: InkWell(
        onTap: () => showTajweedLegend(context, riwayah),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
          child: Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 6, children: [
            for (final (rule, name, _) in tajweedLegend(t, riwayah))
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: tajweedColor(rule, theme.brightness), shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Flexible(child: Text(name, style: TextStyle(fontSize: 12, color: theme.hintColor))),
              ]),
          ]),
        ),
      ),
    );
  }
}

Future<void> showTajweedLegend(BuildContext context, Riwayah riwayah) {
  final t = AppLocalizations.of(context);
  final theme = Theme.of(context);
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
        Text(t.tajweedLegend, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final (rule, name, info) in tajweedLegend(t, riwayah))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(color: tajweedColor(rule, theme.brightness), borderRadius: BorderRadius.circular(6)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(info, style: TextStyle(fontSize: 13, color: theme.hintColor)),
                ]),
              ),
            ]),
          ),
        const SizedBox(height: 8),
        Text(riwayah == Riwayah.warsh ? t.tajweedSourceWarsh : t.tajweedSource, style: TextStyle(fontSize: 12, color: theme.hintColor)),
      ]),
    ),
  );
}
