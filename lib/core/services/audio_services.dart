import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:islami/core/services/shared_prefs.dart';
import 'package:islami/core/utils/app_images.dart';
import 'package:islami/features/Radio/data/models/audio_model.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

class AudioService {
  // نمط Singleton
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal() {
    _trackProgress();
  }

  final AudioPlayer audioPlayer = AudioPlayer();

  // ===== كمّل الاستماع =====
  // آخر تلاوة كاملة (سورة لقارئ) ومكان الوقوف فيها بيتحفظوا، عشان لما المستخدم
  // يرجع يشغّل يكمّل من نفس المكان. الإذاعة والآيات المنفردة مش بتتحفظ

  static const String _lastListeningKey = 'last_recitation';

  /// القايمة اللي شغالة دلوقتي لو كانت تلاوات كاملة، وإلا null
  List<AudioModel>? _recitationPlaylist;
  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);

  /// بيتغير مع كل حفظ أو مسح عشان كارت "كمّل الاستماع" يتحدث
  final ValueNotifier<LastListening?> lastListening = ValueNotifier(
    LastListening.fromPrefs(Prefs.getData(key: _lastListeningKey)),
  );

  static bool _isRecitation(AudioModel audio) =>
      audio.id.startsWith('recitation_');

  void _trackProgress() {
    // كل 5 ثواني وقت التشغيل، وعلى طول مع الإيقاف أو تغيير السورة
    audioPlayer.positionStream.listen((_) {
      if (!audioPlayer.playing) return;
      if (DateTime.now().difference(_lastSave) < const Duration(seconds: 5)) {
        return;
      }
      unawaited(_saveProgress());
    });
    audioPlayer.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        // التلاوة خلصت لآخرها، فمفيش حاجة نكمّلها
        if (_recitationPlaylist != null) unawaited(clearLastListening());
        return;
      }
      if (!state.playing) unawaited(_saveProgress());
    });
    audioPlayer.currentIndexStream.listen((_) => unawaited(_saveProgress()));
  }

  Future<void> _saveProgress() async {
    final playlist = _recitationPlaylist;
    final index = audioPlayer.currentIndex;
    if (playlist == null || index == null || index >= playlist.length) return;
    // قبل ما الملف يتحمّل المكان بيبقى صفر، فمنمسحش مكان محفوظ بيه
    if (audioPlayer.processingState == ProcessingState.idle ||
        audioPlayer.processingState == ProcessingState.loading) {
      return;
    }
    _lastSave = DateTime.now();
    final last = LastListening(
      playlist: playlist,
      index: index,
      position: audioPlayer.position,
    );
    lastListening.value = last;
    await Prefs.saveData(key: _lastListeningKey, value: last.encode());
  }

  Future<void> clearLastListening() async {
    lastListening.value = null;
    await Prefs.removeData(key: _lastListeningKey);
  }

  /// بيشغّل آخر تلاوة من نفس المكان اللي وقفت عنده
  Future<void> resumeLastListening() async {
    final last = lastListening.value;
    if (last == null) return;
    await playList(
      last.playlist,
      initialIndex: last.index,
      initialPosition: last.position,
    );
  }

  // جلب الـ ID الخاص بالملف الصوتي اللي شغال دلوقتي (من المشغل مباشرة)
  String? get currentPlayingId {
    final currentTag = audioPlayer.sequenceState.currentSource?.tag;
    if (currentTag is MediaItem) {
      return currentTag.id;
    }
    return null;
  }

  // صورة الإشعار وشاشة القفل: أيقونة التطبيق من الـ assets. شريط الإشعارات
  // مش بيقرا الـ assets، فبتتنسخ مرة واحدة لملف في الـ cache.
  // (قبل كده كانت لينك لصورة Unsplash+ مدفوعة بتتنزل بعرض 2360 مع كل تشغيل)
  Future<Uri?>? _artUri;
  Future<Uri?> get _art => _artUri ??= _copyArt();

  static Future<Uri?> _copyArt() async {
    try {
      final file = File('${Directory.systemTemp.path}/islami_media_art.png');
      // بتتكتب مرة في كل تشغيلة (23KB) عشان لو الأيقونة اتغيرت في تحديث
      final data = await rootBundle.load(Assets.imagesAppIcon);
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      return file.uri;
    } catch (e) {
      log('failed to prepare media art: $e');
      return null;
    }
  }

  MediaItem _mediaItem(AudioModel audio, Uri? art) => MediaItem(
    id: audio.id,
    title: audio.title,
    artist: audio.subtitle,
    artUri: art,
  );

  // 1. دالة تشغيل ملف صوتي واحد
  Future<void> playSingle(AudioModel audio) async {
    // التحقق من المصدر الفعلي لمنع التقطيع لو ضغطنا على نفس الراديو
    if (currentPlayingId == audio.id && audioPlayer.playing) {
      return;
    }
    // آخر مكان في التلاوة اللي كانت شغالة بيتحفظ قبل ما تتبدل
    await _saveProgress();
    _recitationPlaylist = null;

    final audioSource = AudioSource.uri(
      Uri.parse(audio.url),
      tag: _mediaItem(audio, await _art),
    );

    if (!await _load(() => audioPlayer.setAudioSource(audioSource))) return;
    await audioPlayer.play();
  }

  // 2. دالة تشغيل قائمة صوتيات
  Future<void> playList(
    List<AudioModel> playlist, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
  }) async {
    await _saveProgress();
    _recitationPlaylist = playlist.every(_isRecitation) ? playlist : null;
    final art = await _art;
    final List<AudioSource> audioSources = [
      for (final audio in playlist)
        AudioSource.uri(Uri.parse(audio.url), tag: _mediaItem(audio, art)),
    ];

    final loaded = await _load(
      () => audioPlayer.setAudioSources(
        audioSources,
        initialIndex: initialIndex,
        initialPosition: initialPosition,
      ),
    );
    if (!loaded) return;
    await audioPlayer.play();
  }

  // التحميل بيفشل لو النت فاصل، أو بيتقطع لو المستخدم شغّل حاجة تانية أو وقّف
  // قبل ما يخلص. الخطأ ده كان بيطلع من غير ما حد يمسكه
  Future<bool> _load(Future<Object?> Function() load) async {
    try {
      await load();
      return true;
    } on PlayerInterruptedException {
      return false;
    } catch (e) {
      log('failed to load audio: $e');
      return false;
    }
  }

  // دوال التحكم
  Future<void> pauseAudio() async => await audioPlayer.pause();
  Future<void> stopAudio() async => await audioPlayer.stop();
}

/// آخر تلاوة اتسمعت: قايمة السور، السورة اللي وقف عندها، ومكانه فيها
class LastListening {
  const LastListening({
    required this.playlist,
    required this.index,
    required this.position,
  });

  final List<AudioModel> playlist;
  final int index;
  final Duration position;

  AudioModel get current => playlist[index];

  String encode() => jsonEncode({
    'index': index,
    'position': position.inMilliseconds,
    'items': [
      for (final audio in playlist)
        {
          'id': audio.id,
          'title': audio.title,
          'subtitle': audio.subtitle,
          'url': audio.url,
        },
    ],
  });

  static LastListening? fromPrefs(Object? value) {
    if (value is! String) return null;
    try {
      final json = jsonDecode(value) as Map<String, dynamic>;
      final playlist = [
        for (final item in json['items'] as List)
          AudioModel(
            id: item['id'] as String,
            title: item['title'] as String,
            subtitle: item['subtitle'] as String?,
            url: item['url'] as String,
          ),
      ];
      final index = json['index'] as int;
      if (index < 0 || index >= playlist.length) return null;
      return LastListening(
        playlist: playlist,
        index: index,
        position: Duration(milliseconds: json['position'] as int),
      );
    } catch (e) {
      log('invalid saved listening position: $e');
      return null;
    }
  }
}
