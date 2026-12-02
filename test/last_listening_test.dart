import 'package:flutter_test/flutter_test.dart';
import 'package:islami/core/services/audio_services.dart';
import 'package:islami/features/Radio/data/models/audio_model.dart';
import 'package:islami/features/Timer/data/prayer_times_service.dart';

void main() {
  test('the last recitation survives being saved and read back', () {
    final last = LastListening(
      playlist: [
        for (final surah in [1, 2])
          AudioModel(
            id: 'recitation_7_1_$surah',
            title: 'سورة $surah',
            subtitle: 'العفاسي',
            url: 'https://example.com/$surah.mp3',
          ),
      ],
      index: 1,
      position: const Duration(minutes: 23, seconds: 10),
    );
    final restored = LastListening.fromPrefs(last.encode())!;
    expect(restored.index, 1);
    expect(restored.position, const Duration(minutes: 23, seconds: 10));
    expect(restored.current.id, 'recitation_7_1_2');
    expect(restored.current.subtitle, 'العفاسي');
    expect(restored.playlist.length, 2);
  });

  test('a missing or broken saved recitation is ignored', () {
    expect(LastListening.fromPrefs(null), isNull);
    expect(LastListening.fromPrefs('not json'), isNull);
    expect(
      LastListening.fromPrefs('{"index":3,"position":0,"items":[]}'),
      isNull,
    );
  });

  test('prayer clock uses 12 hours with Western digits', () {
    final time = DateTime(2026, 1, 1, 15, 5);
    expect(PrayerNotifications.formatClock(time, arabic: true), '3:05 م');
    expect(PrayerNotifications.formatClock(time, arabic: false), '3:05 PM');
    expect(
      PrayerNotifications.formatClock(
        DateTime(2026, 1, 1, 0, 30),
        arabic: true,
      ),
      '12:30 ص',
    );
  });
}
