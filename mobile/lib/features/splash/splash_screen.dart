import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../auth/auth_controller.dart';

/// Écran de lancement : wordmark serif sur café, le temps de restaurer la session.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await Future.wait([
      ref.read(authProvider.future).catchError((_) => null),
      Future<void>.delayed(AppDurations.splashHold),
    ]);
    if (mounted) context.go(homeFor(ref.read(authProvider).valueOrNull));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final animate = !reduceMotion(context);

    Widget content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(AppConfig.appName, style: t.displayLarge?.copyWith(color: c.onPrimary)),
        const SizedBox(height: AppSpacing.xs),
        Text('BEAUTÉ · COIFFURE · BIEN-ÊTRE', style: t.labelSmall?.copyWith(color: c.onPrimary)),
      ],
    );
    if (animate) {
      content = content
          .animate()
          .fadeIn(duration: AppDurations.slow, curve: AppCurves.enter)
          .scaleXY(begin: .96, end: 1, duration: AppDurations.slow, curve: AppCurves.enter);
    }

    return Scaffold(
      backgroundColor: c.primary,
      body: Center(child: content),
    );
  }
}
