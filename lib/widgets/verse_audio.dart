import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../data/quran.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/quran_text.dart';
import 'common.dart';

/// The player's source for one verse of [rc] ([id]: the verse's position in the Hafs text).
Future<AudioSource> verseSource(Reciter rc, int id) async {
  final v = await QuranText.verseAudio(rc, id);
  final file = AudioSource.uri(Uri.parse(v.url));
  return v.start == null ? file : ClippingAudioSource(child: file, start: v.start, end: v.end);
}

/// Gives [player] new sources, in place of the ones it has.
/// On the web, just_audio (0.10) keeps playing its first sources when it is given others while active, so there
/// the new ones are added after the old ones, which are then removed. (Stopping the player instead would make
/// a new audio element, which iPhone browsers refuse to play without a tap.)
Future<void> setSources(AudioPlayer player, List<AudioSource> sources) async {
  final old = player.audioSources.length;
  if (!kIsWeb || old == 0 || player.processingState == ProcessingState.idle) {
    await player.setAudioSources(sources);
    return;
  }
  await player.addAudioSources(sources);
  await player.seek(Duration.zero, index: old);
  await player.removeAudioSourceRange(0, old);
}

/// Says which verses of a Hafs page are heard in another voice than the reciter's, if any.
class OtherVoiceNote extends StatelessWidget {
  const OtherVoiceNote({super.key, required this.reciter, required this.page});
  final Reciter reciter;
  final int page;

  @override
  Widget build(BuildContext context) {
    if (reciter.times == null) return const SizedBox.shrink();
    final t = AppLocalizations.of(context);
    final ar = isArabic(context);
    return FutureBuilder(
      key: ValueKey('${reciter.id}-$page'),
      future: QuranText.otherVoices(reciter, page),
      builder: (context, snap) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final o in snap.data ?? const <OtherVoice>[])
          Text(
            t.otherVoiceNote(Quran.surahName(o.surah, arabic: ar), o.from == o.to ? '${o.from}' : '${o.from}-${o.to}', o.nameEn.isEmpty ? t.otherReciter : (ar ? o.nameAr : o.nameEn)),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
          ),
      ]),
    );
  }
}
