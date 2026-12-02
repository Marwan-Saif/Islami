import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:islami/core/helper_functions/app_router.dart';
import 'package:islami/core/services/audio_services.dart';
import 'package:islami/core/services/get_it.dart';
import 'package:islami/features/Radio/domain/recitations_repo.dart';
import 'package:islami/core/utils/app_colors.dart';
import 'package:islami/features/Radio/data/models/audio_model.dart';
import 'package:islami/generated/l10n.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

class RadioView extends StatefulWidget {
  const RadioView({super.key});

  @override
  State<RadioView> createState() => _RadioViewState();
}

class _RadioViewState extends State<RadioView> {
  @override
  Widget build(BuildContext context) {
    final lastSelection = getit.get<RecitationsRepo>().getLastSelection();
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      // الأيقونة اللي فوق كانت بتركب على شريط الساعة والبطارية
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top,
        bottom: MediaQuery.paddingOf(context).bottom + 16,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 20.h),

            Center(
              child: Column(
                children: [
                  Icon(
                    Icons.radio_rounded,
                    color: AppColors.primaryColor,
                    size: 45.sp,
                  ),
                  Text(
                    S.of(context).radioAndRecitations,
                    style: GoogleFonts.amiri(
                      color: AppColors.text,
                      fontSize: 28.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 30.h),

            const ContinueListeningCard(),

            const LiveRadioCard(),

            SizedBox(height: 30.h),

            Text(
              S.of(context).audioLibrary,
              style: TextStyle(
                color: AppColors.text,
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
              ),
            ),

            SizedBox(height: 16.h),

            _buildSelectionCard(
              title: S.of(context).chooseReciter,
              subtitle: S.of(context).chooseReciterSubtitle,
              icon: Icons.person_search_rounded,
              onTap: () async {
                await context.push(AppRouter.recitersView);
                // عشان اسم القارئ في الكارت التاني يتحدث
                if (mounted) setState(() {});
              },
            ),

            SizedBox(height: 16.h),

            _buildSelectionCard(
              title: S.of(context).chooseRecitation,
              subtitle: S
                  .of(context)
                  .surahsByReciter(lastSelection.reciter.name),
              icon: Icons.menu_book_rounded,
              onTap: () async {
                await context.push(
                  AppRouter.reciterSurahsView,
                  extra: lastSelection,
                );
                if (mounted) setState(() {});
              },
            ),

            SizedBox(height: 120.h), // مساحة أمان للـ Bottom Nav Bar
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20.r),
      splashColor: AppColors.primaryColor.withValues(alpha: 0.2),
      child: Container(
        padding: EdgeInsets.all(20.w),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(
            color: AppColors.primaryColor.withValues(alpha: 0.3),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: AppColors.primaryColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(15.r),
              ),
              child: Icon(icon, color: AppColors.primaryColor, size: 30.sp),
            ),

            SizedBox(width: 20.w),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 13.sp,
                    ),
                  ),
                ],
              ),
            ),

            // سهم الدخول
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: AppColors.textFaint,
              size: 18.sp,
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// LiveRadioCard
// ==========================================
class LiveRadioCard extends StatefulWidget {
  const LiveRadioCard({super.key});

  @override
  State<LiveRadioCard> createState() => _LiveRadioCardState();
}

class _LiveRadioCardState extends State<LiveRadioCard> {
  // أخذ نسخة من السيرفس (Singleton) اللي عملناه في الـ Canvas
  final AudioService _audioService = AudioService();

  // تجهيز الـ Playlist كمتغير عشان نقدر نقارن بيه في الـ UI
  // getter عشان الأسماء تتبني بلغة التطبيق الحالية
  List<AudioModel> get playlist => [
    // دي إذاعات بث مباشر لكل قارئ مش سور معينة
    AudioModel(
      id: 'radio_abdulbari_mohammad',
      title: S.of(context).radioAbdulbari,
      subtitle: S.of(context).liveBroadcast,
      url: "https://backup.qurango.net/radio/abdulbari_mohammad",
    ),
    AudioModel(
      id: 'radio_abdullah_basfer',
      title: S.of(context).radioBasfar,
      subtitle: S.of(context).liveBroadcast,
      url: "https://backup.qurango.net/radio/abdullah_basfer",
    ),
    AudioModel(
      id: 'radio_abdullah_khayyat',
      title: S.of(context).radioKhayat,
      subtitle: S.of(context).liveBroadcast,
      url: "https://backup.qurango.net/radio/abdullah_khayyat",
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24.r),
        gradient: AppColors.goldGradient,
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryColor.withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            bottom: -20,
            child: Icon(
              Icons.mosque_rounded,
              size: 150.sp,
              color: AppColors.onPrimary.withValues(alpha: 0.1),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(24.w),
            // الحالة بتتراقب هنا كمان عشان الكارت يرجع للإذاعة لما المشغل يقف خالص
            child: StreamBuilder<PlayerState>(
              stream: _audioService.audioPlayer.playerStateStream,
              builder: (context, _) => StreamBuilder<SequenceState?>(
                // 1. هنا بنراقب إيه اللي شغال دلوقتي في المشغل بالكامل
                stream: _audioService.audioPlayer.sequenceStateStream,
                builder: (context, sequenceSnapshot) {
                  final currentTag = sequenceSnapshot.data?.currentSource?.tag;
                  // بعد stop المشغل بيفضل شايل آخر حاجة اتشغلت (آية أو سورة)،
                  // فكان الكارت بيعرضها وزرار التشغيل بيرجعها بدل الإذاعة
                  final idle =
                      _audioService.audioPlayer.processingState ==
                      ProcessingState.idle;
                  final MediaItem? currentMediaItem =
                      currentTag is MediaItem && !idle ? currentTag : null;

                  // 2. بنحدد النصوص: لو في حاجة شغالة نعرضها، لو مفيش نعرض أول عنصر في الـ Playlist
                  final String displayTitle =
                      currentMediaItem?.title ?? playlist.first.title;
                  final String displaySubtitle =
                      currentMediaItem?.artist ?? playlist.first.subtitle;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // النصوص بقت تتغير ديناميكياً
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displaySubtitle, // اسم القارئ (مثل: عبد الباري محمد)
                            style: TextStyle(
                              color: AppColors.onPrimary.withValues(
                                alpha: 0.75,
                              ),
                              fontSize: 14.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          // أسماء سور التلاوات متشكلة فالتشكيل بيطلع لفوق
                          SizedBox(height: 6.h),
                          Text(
                            displayTitle, // اسم السورة أو الإذاعة (مثل: سورة الفاتحة)
                            style: GoogleFonts.amiri(
                              color: AppColors.onPrimary,
                              fontSize: 26.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),

                      // زرار التشغيل
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: StreamBuilder<PlayerState>(
                          stream: _audioService.audioPlayer.playerStateStream,
                          builder: (context, playerSnapshot) {
                            final playerState = playerSnapshot.data;
                            final processingState =
                                playerState?.processingState;
                            final playing = playerState?.playing ?? false;

                            final bool isLoading =
                                processingState == ProcessingState.loading ||
                                processingState == ProcessingState.buffering;

                            // 1. حالة التحميل
                            if (isLoading) {
                              return _buildPlayButton(
                                child: Padding(
                                  padding: EdgeInsets.all(15.w),
                                  child: CircularProgressIndicator(
                                    color: AppColors.primaryColor,
                                    strokeWidth: 3,
                                  ),
                                ),
                              );
                            }
                            // 2. حالة التشغيل (يعرض Pause)
                            else if (playing) {
                              return _buildPlayButton(
                                icon: Icons.pause_rounded,
                                onTap: _audioService.pauseAudio,
                              );
                            }
                            // 3. حالة الإيقاف أو البداية (يعرض Play)
                            else {
                              return _buildPlayButton(
                                icon: Icons.play_arrow_rounded,
                                onTap: () async {
                                  if (currentMediaItem != null) {
                                    // لو في ملف محمل فعلاً لكن متوقف، كمل تشغيله
                                    await _audioService.audioPlayer.play();
                                  } else {
                                    // لو مفيش أي حاجة شغالة، ابدأ القائمة من الأول
                                    await _audioService.playList(playlist);
                                  }
                                },
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // دالة مساعدة لرسم الزرار الدائري بأسلوب نظيف
  Widget _buildPlayButton({
    IconData? icon,
    Widget? child,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 60.w,
        height: 60.w,
        decoration: BoxDecoration(
          color: AppColors.backgroundColor,
          shape: BoxShape.circle,
        ),
        child: child ?? Icon(icon, color: AppColors.primaryColor, size: 35.sp),
      ),
    );
  }
}

// ==========================================
// ContinueListeningCard
// ==========================================
/// آخر تلاوة اتسمعت ومكان الوقوف فيها، وزرار يكمّل منه على طول.
/// بيختفي طول ما فيه تلاوة متحمّلة في المشغل (كارت الإذاعة بيعرضها ساعتها)
class ContinueListeningCard extends StatelessWidget {
  const ContinueListeningCard({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = AudioService();
    return ValueListenableBuilder<LastListening?>(
      valueListenable: audio.lastListening,
      builder: (context, last, _) => StreamBuilder<PlayerState>(
        stream: audio.audioPlayer.playerStateStream,
        builder: (context, _) {
          final loaded =
              audio.audioPlayer.processingState != ProcessingState.idle &&
              (audio.currentPlayingId?.startsWith('recitation_') ?? false);
          if (last == null || loaded) return const SizedBox.shrink();
          return Padding(
            padding: EdgeInsets.only(bottom: 16.h),
            child: Material(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(20.r),
              child: InkWell(
                onTap: audio.resumeLastListening,
                borderRadius: BorderRadius.circular(20.r),
                child: Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(
                      color: AppColors.primaryColor.withValues(alpha: 0.5),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 52.r,
                        height: 52.r,
                        decoration: BoxDecoration(
                          gradient: AppColors.goldGradient,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: AppColors.onPrimary,
                          size: 32.r,
                        ),
                      ),
                      SizedBox(width: 14.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              S.of(context).continueListening,
                              style: TextStyle(
                                color: AppColors.primaryColor,
                                fontSize: 13.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              last.current.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.amiri(
                                color: AppColors.text,
                                fontSize: 20.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${last.current.subtitle} · ${S.of(context).stoppedAt(formatPosition(last.position))}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textFaint,
                                fontSize: 12.sp,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: S.of(context).dismiss,
                        onPressed: audio.clearLastListening,
                        icon: Icon(
                          Icons.close_rounded,
                          color: AppColors.textFaint,
                          size: 20.r,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 05:07 أو 1:02:09
String formatPosition(Duration duration) {
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return duration.inHours > 0
      ? '${duration.inHours}:$minutes:$seconds'
      : '$minutes:$seconds';
}
