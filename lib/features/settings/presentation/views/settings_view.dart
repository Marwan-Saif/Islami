import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:islami/core/services/app_settings.dart';
import 'package:islami/core/services/local_scheduled_notification.dart';
import 'package:islami/core/utils/app_colors.dart';
import 'package:islami/core/widgets/appbar.dart';
import 'package:islami/features/Timer/data/azkar_notifications.dart';
import 'package:islami/features/Quran/data/ayah_reciters.dart';
import 'package:islami/features/Quran/presentation/views/widgets/ayah_actions_sheet.dart';
import 'package:islami/features/Timer/data/prayer_settings_data.dart';
import 'package:islami/features/Timer/data/prayer_times_service.dart';
import 'package:islami/features/settings/presentation/views/widgets/about_section.dart';
import 'package:islami/features/settings/presentation/views/widgets/settings_widgets.dart';
import 'package:islami/generated/l10n.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final _settings = AppSettings.instance;
  // معاينة الأصوات بـ audioplayers لأن just_audio_background بيسمح بمشغل واحد بس
  final AudioPlayer _preview = AudioPlayer();
  AdhanSound? _previewing;
  // null لحد ما نعرف، والزرار بيظهر بس لو الإذن مقفول فعلاً
  bool? _exactAlarmsAllowed;
  bool? _notificationsAllowed;
  // لما المستخدم يرجع من إعدادات الموبايل بنقرا الأذونات تاني
  late final AppLifecycleListener _lifecycle;

  static const Map<AdhanSound, String> _soundAssets = {
    AdhanSound.full: 'sound/azan.mp3',
    AdhanSound.short: 'sound/azan_short.wav',
    AdhanSound.tone: 'sound/notification.wav',
  };

  @override
  void initState() {
    super.initState();
    _preview.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _previewing = null);
    });
    _lifecycle = AppLifecycleListener(onResume: _readPermissions);
    _readPermissions();
  }

  Future<void> _requestExactAlarms() async {
    final allowed = await NotificationHelper.requestExactAlarms();
    if (!mounted) return;
    setState(() => _exactAlarmsAllowed = allowed);
    if (allowed) await NotificationHelper.rescheduleAfterExactAlarmGrant();
  }

  Future<void> _readPermissions() async {
    final exact = await NotificationHelper.canScheduleExact();
    final notifications = await NotificationHelper.notificationsEnabled();
    if (!mounted) return;
    setState(() {
      _exactAlarmsAllowed = exact;
      _notificationsAllowed = notifications;
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _preview.dispose();
    super.dispose();
  }

  Future<void> _togglePreview(AdhanSound sound) async {
    await _preview.stop();
    if (_previewing == sound) {
      setState(() => _previewing = null);
      return;
    }
    setState(() => _previewing = sound);
    await _preview.play(AssetSource(_soundAssets[sound]!));
  }

  Future<void> _setAdhanSound(AdhanSound sound) async {
    await _settings.setAdhanSound(sound);
    if (!mounted) return;
    setState(() {});
    // الإشعارات المجدولة لازم تتجدول تاني على الـ channel بتاعة الصوت الجديد
    await PrayerNotifications.scheduleUpcoming();
  }

  Future<void> _setLanguage(String code) async {
    await _settings.setLanguage(code);
    // نصوص الإشعارات بتتكتب وقت الجدولة، فبنجدولها تاني باللغة الجديدة
    await AzkarNotifications.scheduleFromStorage();
    await PrayerNotifications.scheduleUpcoming();
  }

  Future<T?> _pickFromSheet<T>({
    required String title,
    required List<T> options,
    required String Function(T option) label,
    required bool Function(T option) isSelected,
    Widget? header,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        side: BorderSide(color: AppColors.primaryColor, width: 1.5),
      ),
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 14.h),
              Text(
                title,
                style: GoogleFonts.amiri(
                  color: AppColors.primaryColor,
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (header != null) header,
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final option in options)
                      ListTile(
                        onTap: () => Navigator.of(context).pop(option),
                        title: Text(
                          label(option),
                          style: TextStyle(
                            color: AppColors.text,
                            fontSize: 15.sp,
                          ),
                        ),
                        trailing: isSelected(option)
                            ? Icon(Icons.check, color: AppColors.primaryColor)
                            : null,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickMethod() async {
    final current = PrayerTimesService.method;
    final picked = await _pickFromSheet<PrayerMethodOption>(
      title: S.of(context).prayerCalculationMethod,
      options: kPrayerMethods,
      label: (m) => m.name,
      isSelected: (m) => m.key == current.key,
    );
    if (picked == null) return;
    await PrayerTimesService.setMethod(picked);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _pickLocation() async {
    final current = PrayerTimesService.manualCity;
    bool useGps = false;
    final picked = await _pickFromSheet<PrayerCity>(
      title: S.of(context).location,
      options: kPrayerCities,
      label: (c) => c.name,
      isSelected: (c) => c.key == current?.key,
      header: Builder(
        builder: (sheetContext) => ListTile(
          onTap: () {
            useGps = true;
            Navigator.of(sheetContext).pop();
          },
          leading: Icon(Icons.my_location, color: AppColors.primaryColor),
          title: Text(
            S.of(context).useMyLocation,
            style: TextStyle(color: AppColors.primaryColor, fontSize: 15.sp),
          ),
          trailing: current == null
              ? Icon(Icons.check, color: AppColors.primaryColor)
              : null,
        ),
      ),
    );
    if (useGps) {
      final updated = await PrayerTimesService.updateLocation(request: true);
      if (updated) unawaited(PrayerNotifications.scheduleUpcoming());
      if (!mounted) return;
      setState(() {});
      if (!updated) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.of(context).enableLocationHint)),
        );
      }
    } else if (picked != null) {
      await PrayerTimesService.setManualCity(picked);
      if (!mounted) return;
      setState(() {});
    }
  }

  /// لو المواقيت مش مظبوطة: بنجيب الموقع الحالي من الـ GPS (وبنلغي المدينة
  /// اليدوي)، وبنعيد حساب المواقيت وجدولة الأذان مهما كانت المسافة
  Future<void> _recalculateTimes() async {
    final messenger = ScaffoldMessenger.of(context);
    final s = S.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(s.locatingYou),
        duration: const Duration(seconds: 15),
      ),
    );
    final updated = await PrayerTimesService.updateLocation(request: true);
    if (updated) await PrayerNotifications.scheduleUpcoming();
    messenger.hideCurrentSnackBar();
    if (!mounted) return;
    setState(() {});
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          updated ? s.timesUpdatedForLocation : s.enableLocationHint,
        ),
      ),
    );
  }

  Future<void> _pickReciter() async {
    final current = selectedAyahReciter;
    final picked = await _pickFromSheet<AyahReciter>(
      title: S.of(context).defaultAyahReciter,
      options: kAyahReciters,
      label: (r) => r.name,
      isSelected: (r) => r.id == current.id,
    );
    if (picked == null) return;
    await saveAyahReciter(picked);
    if (!mounted) return;
    setState(() {});
  }

  String get _locationLabel {
    final city = PrayerTimesService.manualCity;
    if (city != null) return city.name;
    return PrayerTimesService.usesDeviceLocation
        ? S.of(context).myLocation
        : S.of(context).defaultCity(S.of(context).defaultCityName);
  }

  @override
  Widget build(BuildContext context) {
    final method = PrayerTimesService.method;
    return Scaffold(
      backgroundColor: AppColors.backgroundColor,
      appBar: customAppBar(context, S.of(context).settings),
      body: ListView(
        padding: EdgeInsets.all(16.r),
        children: [
          SettingsSection(
            title: S.of(context).language,
            icon: Icons.language_rounded,
            children: [
              SegmentedChoice<String>(
                options: const {'ar': 'العربية', 'en': 'English'},
                selected: _settings.locale.value.languageCode,
                onChanged: _setLanguage,
              ),
            ],
          ),
          SettingsSection(
            title: S.of(context).appearance,
            icon: Icons.contrast_rounded,
            children: [
              SegmentedChoice<ThemeMode>(
                options: {
                  ThemeMode.system: S.of(context).themeSystem,
                  ThemeMode.light: S.of(context).themeLight,
                  ThemeMode.dark: S.of(context).themeDark,
                },
                selected: _settings.themeMode.value,
                onChanged: _settings.setThemeMode,
              ),
            ],
          ),
          SettingsSection(
            title: S.of(context).adhanSound,
            icon: Icons.volume_up_rounded,
            children: [
              RadioGroup<AdhanSound>(
                groupValue: _settings.adhanSound,
                onChanged: (value) => _setAdhanSound(value!),
                child: Column(
                  children: [
                    for (final sound in AdhanSound.values)
                      RadioListTile<AdhanSound>(
                        value: sound,
                        activeColor: AppColors.primaryColor,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          switch (sound) {
                            AdhanSound.full => S.of(context).adhanFull,
                            AdhanSound.short => S.of(context).adhanShort,
                            AdhanSound.tone => S.of(context).adhanTone,
                            AdhanSound.silent => S.of(context).adhanSilent,
                          },
                          style: TextStyle(
                            color: AppColors.text,
                            fontSize: 15.sp,
                          ),
                        ),
                        secondary: _soundAssets.containsKey(sound)
                            ? IconButton(
                                onPressed: () => _togglePreview(sound),
                                tooltip: S.of(context).listen,
                                icon: Icon(
                                  _previewing == sound
                                      ? Icons.stop_circle_outlined
                                      : Icons.play_circle_outline,
                                  color: AppColors.primaryColor,
                                ),
                              )
                            : null,
                      ),
                  ],
                ),
              ),
            ],
          ),
          SettingsSection(
            title: S.of(context).prayerTimes,
            icon: Icons.access_time_rounded,
            children: [
              SettingsTile(
                title: S.of(context).calculationMethod,
                value: method.name,
                onTap: _pickMethod,
              ),
              SettingsTile(
                title: S.of(context).location,
                value: _locationLabel,
                onTap: _pickLocation,
              ),
              SettingsTile(
                title: S.of(context).recalculateTimes,
                value: S.of(context).recalculateTimesHint,
                icon: Icons.my_location_rounded,
                onTap: _recalculateTimes,
              ),
              Padding(
                padding: EdgeInsets.only(top: 8.h),
                child: SegmentedChoice<bool>(
                  options: {
                    false: S.of(context).asrShafi,
                    true: S.of(context).asrHanafi,
                  },
                  selected: PrayerTimesService.isHanafi,
                  onChanged: (hanafi) async {
                    await PrayerTimesService.setHanafi(hanafi);
                    if (!mounted) return;
                    setState(() {});
                  },
                ),
              ),
            ],
          ),
          SettingsSection(
            title: S.of(context).adhanPerPrayer,
            icon: Icons.notifications_active_rounded,
            children: [
              SwitchListTile(
                value: PrayerNotifications.isEnabled,
                onChanged: (enabled) async {
                  await PrayerNotifications.setEnabled(enabled);
                  if (!mounted) return;
                  setState(() {});
                },
                activeThumbColor: AppColors.primaryColor,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  S.of(context).adhanMasterSwitch,
                  style: TextStyle(
                    color: AppColors.primaryColor,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              // الإشعارات مقفولة: الأذان مش هيظهر خالص، فده أهم من إذن المنبّهات
              if (_notificationsAllowed == false &&
                  PrayerNotifications.isEnabled)
                ListTile(
                  onTap: Geolocator.openAppSettings,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.notifications_off_rounded,
                    color: AppColors.danger,
                  ),
                  title: Text(
                    S.of(context).notificationsOffTile,
                    style: TextStyle(color: AppColors.danger, fontSize: 14.sp),
                  ),
                )
              else if (_exactAlarmsAllowed == false &&
                  PrayerNotifications.isEnabled)
                ListTile(
                  onTap: _requestExactAlarms,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.alarm_off_rounded,
                    color: AppColors.warning,
                  ),
                  title: Text(
                    S.of(context).exactAlarmTile,
                    style: TextStyle(color: AppColors.warning, fontSize: 14.sp),
                  ),
                ),
              Divider(color: AppColors.divider, height: 1),
              for (int prayer = 0; prayer < 5; prayer++)
                SwitchListTile(
                  value: PrayerNotifications.isPrayerEnabled(prayer),
                  // لما الأذان كله مقفول المفاتيح دي ملهاش تأثير، فبتبان مقفولة
                  onChanged: PrayerNotifications.isEnabled
                      ? (enabled) async {
                          await PrayerNotifications.setPrayerEnabled(
                            prayer,
                            enabled,
                          );
                          if (!mounted) return;
                          setState(() {});
                        }
                      : null,
                  activeThumbColor: AppColors.primaryColor,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    S.of(context).prayerName(prayerDisplayName(prayer)),
                    style: TextStyle(
                      color: PrayerNotifications.isEnabled
                          ? AppColors.text
                          : AppColors.textFaint,
                      fontSize: 15.sp,
                    ),
                  ),
                ),
            ],
          ),
          SettingsSection(
            title: S.of(context).reminderBeforePrayer,
            icon: Icons.alarm_rounded,
            children: [
              Text(
                S.of(context).reminderHint,
                style: TextStyle(color: AppColors.textFaint, fontSize: 13.sp),
              ),
              SizedBox(height: 8.h),
              Wrap(
                spacing: 8.w,
                runSpacing: 6.h,
                children: [
                  for (final minutes in PrayerNotifications.reminderOptions)
                    ChoiceChip(
                      label: Text(
                        minutes == 0
                            ? S.of(context).off
                            : S.of(context).minutesCount(minutes),
                      ),
                      selected: PrayerNotifications.reminderMinutes == minutes,
                      onSelected: (_) async {
                        await PrayerNotifications.setReminderMinutes(minutes);
                        if (!mounted) return;
                        setState(() {});
                      },
                      selectedColor: AppColors.primaryColor,
                      backgroundColor: AppColors.surfaceHigh,
                      labelStyle: TextStyle(
                        color: PrayerNotifications.reminderMinutes == minutes
                            ? AppColors.backgroundColor
                            : AppColors.text,
                      ),
                    ),
                ],
              ),
              // العدّاد التنازلي في شريط الإشعارات بيعتمد على chronometer
              // أندرويد، ومش موجود على iOS
              if (defaultTargetPlatform == TargetPlatform.android) ...[
                SizedBox(height: 8.h),
                Divider(color: AppColors.divider, height: 1),
                SwitchListTile(
                  value: PrayerNotifications.countdownEnabled,
                  onChanged: (enabled) async {
                    await PrayerNotifications.setCountdownEnabled(enabled);
                    if (!mounted) return;
                    setState(() {});
                  },
                  activeThumbColor: AppColors.primaryColor,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    S.of(context).prayerCountdown,
                    style: TextStyle(color: AppColors.text, fontSize: 15.sp),
                  ),
                  subtitle: Text(
                    S.of(context).prayerCountdownHint,
                    style: TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 13.sp,
                    ),
                  ),
                ),
              ],
            ],
          ),
          SettingsSection(
            title: S.of(context).reading,
            icon: Icons.menu_book_rounded,
            children: [
              Text(
                S.of(context).quranFontSize,
                style: TextStyle(color: AppColors.textMuted, fontSize: 14.sp),
              ),
              Slider(
                value: _settings.quranFontSize,
                min: AppSettings.minFontSize,
                max: AppSettings.maxFontSize,
                divisions: 8,
                activeColor: AppColors.primaryColor,
                label: _settings.quranFontSize.round().toString(),
                onChanged: (size) async {
                  await _settings.setQuranFontSize(size);
                  if (!mounted) return;
                  setState(() {});
                },
              ),
              Text(
                'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
                textAlign: TextAlign.center,
                style: GoogleFonts.amiri(
                  color: AppColors.primaryColor,
                  fontSize: _settings.quranFontSize.sp,
                ),
              ),
              SettingsTile(
                title: S.of(context).defaultAyahReciter,
                value: selectedAyahReciter.name,
                onTap: _pickReciter,
              ),
              SwitchListTile(
                value: _settings.showTranslation,
                onChanged: (show) async {
                  await _settings.setShowTranslation(show);
                  if (!mounted) return;
                  setState(() {});
                },
                activeThumbColor: AppColors.primaryColor,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  S.of(context).showEnglishTranslation,
                  style: TextStyle(color: AppColors.text, fontSize: 15.sp),
                ),
                subtitle: Text(
                  'Saheeh International',
                  style: TextStyle(color: AppColors.textFaint, fontSize: 12.sp),
                ),
              ),
            ],
          ),
          const AboutSection(),
        ],
      ),
    );
  }
}
