import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:islami/core/services/get_it.dart';
import 'package:islami/core/utils/app_colors.dart';
import 'package:islami/features/Timer/data/azkar_notifications.dart';
import 'package:islami/features/Timer/data/hive/zekr_localdata.dart';
import 'package:islami/features/Timer/domain/zekr_repo.dart';
import 'package:islami/features/Timer/presentation/manager/Azkar/azkar_cubit.dart';
import 'package:islami/generated/l10n.dart';

class NotificationCard extends StatefulWidget {
  const NotificationCard({
    super.key,
    required this.showen,
    required this.index,
  });
  final bool showen;
  final int index;
  @override
  State<NotificationCard> createState() => _NotificationCardState();
}

class _NotificationCardState extends State<NotificationCard> {
  String timePicked = "00:00";
  TimeOfDay timeOfDay = TimeOfDay.now();
  bool selected = false;
  ZekrLocalDataMoel? zekrLocalDataMoel;
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    log("indeeeeeeeex ${widget.index}");
    return BlocProvider(
      create: (context) =>
          AzkarCubit(getit.get<ZekrRepo>())..getAzkarLocalData(),
      child: BlocConsumer<AzkarCubit, AzkarState>(
        listener: (context, state) {},
        builder: (context, state) {
          return state is GetLocalDataLoading
              ? const Center(child: CircularProgressIndicator())
              : Container(
                  padding: EdgeInsetsDirectional.symmetric(
                    vertical: 20.sp,
                    horizontal: 20.sp,
                  ),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: AppColors.primaryColor,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              S.of(context).enableNotifications,
                              maxLines: 2,
                              style: TextStyle(
                                color: AppColors.backgroundColor,
                                fontSize: 22.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Switch(
                            value: context
                                .read<AzkarCubit>()
                                .azkarLocalDataList[widget.index]
                                .zekrAllawed,
                            onChanged: (value) {
                              setState(() {
                                context.read<AzkarCubit>().updatelocalData(
                                  index: widget.index,
                                  allowed: value,
                                );
                                selected = value;
                              });
                            },
                            activeThumbColor: AppColors.primaryColor,
                            activeTrackColor: AppColors.secondaryColor,
                            inactiveThumbColor: AppColors.primaryColor,
                            inactiveTrackColor: AppColors.backgroundColor,
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              S
                                  .of(context)
                                  .notificationTime(
                                    // بيتعرض بنظام الساعة بتاع الموبايل (7:00 ص) بدل 07:00
                                    AzkarNotifications.parseTimeOfDay(
                                      context
                                          .read<AzkarCubit>()
                                          .azkarLocalDataList[widget.index]
                                          .zekrtime,
                                    ).format(context),
                                  ),
                              maxLines: 2,
                              style: TextStyle(
                                color: AppColors.backgroundColor,
                                fontSize: 22.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          // كانت أيقونة لوحدها بلون التطبيق فوق الكارت الدهبي
                          // فمكنتش باينة. دلوقتي زرار واضح بخلفية غامقة
                          Material(
                            color: AppColors.backgroundColor,
                            shape: const StadiumBorder(),
                            child: InkWell(
                              customBorder: const StadiumBorder(),
                              onTap: () {
                                showTimePicker(
                                  context: context,
                                  initialTime:
                                      AzkarNotifications.parseTimeOfDay(
                                        context
                                            .read<AzkarCubit>()
                                            .azkarLocalDataList[widget.index]
                                            .zekrtime,
                                      ),
                                ).then((value) {
                                  // value بيرجع null لو المستخدم داس إلغاء
                                  if (value == null || !context.mounted) return;
                                  log(value.toString());
                                  timeOfDay = value;
                                  timePicked =
                                      "${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}";
                                  log(timePicked);
                                  context.read<AzkarCubit>().updatelocalData(
                                    index: widget.index,
                                    time: timePicked.toString(),
                                  );
                                  setState(() {});
                                });
                              },
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14.w,
                                  vertical: 8.h,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      color: AppColors.primaryColor,
                                      size: 22.r,
                                    ),
                                    SizedBox(width: 6.w),
                                    Text(
                                      S.of(context).changeTime,
                                      style: TextStyle(
                                        color: AppColors.primaryColor,
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
        },
      ),
    );
  }
}
