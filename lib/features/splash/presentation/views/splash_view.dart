import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:islami/constants.dart';
import 'package:islami/core/helper_functions/app_router.dart';
import 'package:islami/core/services/shared_prefs.dart';
import 'package:islami/core/utils/app_colors.dart';
import 'package:islami/core/widgets/brand/brand_header.dart';
import 'package:islami/core/widgets/brand/pattern_background.dart';
import 'package:islami/core/widgets/brand/athar_logo.dart';
import 'package:islami/generated/l10n.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // مفيش صور تتفك قبل الرئيسية (كل الرسومات بالكود)، فالـ splash بيستنى
    // الأنيميشن ووقفة قصيرة بعده
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(
        SplashBody.animationDelay +
            SplashBody.animationDuration +
            const Duration(milliseconds: 250),
      );
      if (!mounted) return;
      // الـ onboarding أول مرة بس، وبعد كده على الرئيسية على طول
      final seen = Prefs.getData(key: kOnboardingSeenKey) == true;
      context.go(seen ? AppRouter.homeView : AppRouter.onBoardingView);
    });
  }

  @override
  Widget build(BuildContext context) {
    return const SplashBody();
  }
}

/// الـ splash بتكمّل الـ native splash بتاعة النظام من غير ما تبان شاشتين:
/// أول frame نفس اللون السادة ونفس الفانوس في نص الشاشة بنفس الحجم
/// ([kSplashLogoSize])، وبعدين الفانوس بيطلع لفوق والاسم والزخرفة بيظهروا
class SplashBody extends StatefulWidget {
  const SplashBody({super.key});

  /// أول frame بتترسم وهي لسه ورا الـ native splash، وبعدها النظام بيعمل
  /// fade للشاشة. الحركة بتستنى ده يخلص، وإلا لحظة الانتقال بتبان والفانوس
  /// متحرك من مكانه
  static const Duration animationDelay = Duration(milliseconds: 450);
  static const Duration animationDuration = Duration(milliseconds: 800);

  @override
  State<SplashBody> createState() => _SplashBodyState();
}

class _SplashBodyState extends State<SplashBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SplashBody.animationDuration,
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(SplashBody.animationDelay, () {
      if (mounted) _controller.forward();
    });
  }

  // الاسم والشعار بيفتحوا مكان تحت الفانوس فبيزقوه لفوق بنعومة
  late final Animation<double> _reveal = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.7, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _text = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.25, 0.85, curve: Curves.easeOut),
  );
  late final Animation<double> _background = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.1, 1, curve: Curves.easeInOut),
  );

  /// المسافة بين نص الشاشة الحقيقي ونص شاشة Flutter (لو مش لحد تحت)
  double _displayOffset(BuildContext context) {
    final view = View.of(context);
    final displayHeight = view.display.size.height / view.devicePixelRatio;
    final viewHeight = MediaQuery.sizeOf(context).height;
    final offset = (displayHeight - viewHeight) / 2;
    // لو الأرقام غريبة (شاشة مقسومة، تابلت بنوافذ...) منحركش حاجة
    return offset > 0 && offset < 40 ? offset : 0;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          FadeTransition(
            opacity: _background,
            child: const PatternBackground(),
          ),
          // في نص الشاشة كلها زي ما النظام بيرسم الأيقونة. شاشة Flutter ممكن
          // تقف فوق شريط التنقل، فبننزل بنص الفرق بينها وبين طول الشاشة
          Transform.translate(
            offset: Offset(0, _displayOffset(context)),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AtharLogo(size: kSplashLogoSize),
                  SizeTransition(
                    sizeFactor: _reveal,
                    axisAlignment: -1,
                    // من غيرها بياخد عرض الشاشة كله والنص بيتزق على جنب
                    fixedCrossAxisSizeFactor: 1,
                    child: FadeTransition(
                      opacity: _text,
                      child: Column(
                        children: [
                          const BrandName(fontSize: 44),
                          const SizedBox(height: 4),
                          Text(
                            S.of(context).appTagline,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: FadeTransition(
                  opacity: _text,
                  child: Text(
                    S.of(context).developedBy,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
