import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../auth/auth_controller.dart';
import '../location/search_area.dart';
import '../onboarding/onboarding_screen.dart';

/// Écran de lancement : mosaïque de photos qui apparaît en cascade sous un
/// voile café, puis le wordmark serif — le temps de restaurer la session.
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
    final results = await Future.wait([
      ref.read(onboardingStoreProvider).isDone().catchError((_) => true),
      ref.read(authProvider.future).catchError((_) => null),
      ref.read(searchAreaStoreProvider).wasAsked().catchError((_) => true),
      Future<void>.delayed(AppDurations.splashHold),
    ]);
    if (!mounted) return;
    final onboarded = results[0] as bool;
    final user = ref.read(authProvider).valueOrNull;
    final asked = results[2] as bool;
    // Les pros gèrent leur salon : pas de question de zone pour eux.
    context.go(
      !onboarded
          ? '/onboarding'
          : !asked && !(user?.isSalon ?? false)
          ? '/location'
          : homeFor(user),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Pré-décodage des photos de l'onboarding pendant le splash.
    for (final it in GlowImages.inspirations.take(9)) {
      precacheImage(AssetImage(it.asset), context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final animate = !reduceMotion(context);
    final photos = GlowImages.inspirations.take(9).toList();

    Widget mosaic = LayoutBuilder(
      builder: (context, box) {
        const gap = AppSpacing.xs;
        // Première image : la zone peut mesurer 0 px (pas encore placée) → pas de taille négative.
        if (box.maxWidth <= gap * 2 || box.maxHeight <= gap * 2) return const SizedBox.shrink();
        final w = (box.maxWidth - gap * 2) / 3;
        final h = (box.maxHeight - gap * 2) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < photos.length; i++)
              SizedBox(
                width: w,
                height: h,
                child: animate
                    ? GlowAssetPhoto(photos[i].asset, radius: AppRadius.content, decodeWidth: w)
                          .animate(delay: AppDurations.stagger * ((i * 4) % 9))
                          .fadeIn(duration: AppDurations.slow, curve: AppCurves.enter)
                          .scaleXY(begin: 1.08, end: 1, duration: AppDurations.crossFade, curve: AppCurves.enter)
                    : GlowAssetPhoto(photos[i].asset, radius: AppRadius.content, decodeWidth: w),
              ),
          ],
        );
      },
    );

    // Le logo s'anime seul (lever des dents) ; le nom arrive ensuite en fondu.
    Widget name = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(AppConfig.appName, style: t.displayLarge?.copyWith(color: c.onPrimary)),
        const SizedBox(height: AppSpacing.xs),
        Text('BEAUTÉ · COIFFURE · BIEN-ÊTRE', style: t.labelSmall?.copyWith(color: c.onPrimary)),
      ],
    );
    if (animate) {
      name = name
          .animate(delay: AppDurations.logoRise * .6)
          .fadeIn(duration: AppDurations.slow, curve: AppCurves.enter)
          .slideY(begin: .2, end: 0, duration: AppDurations.slow, curve: AppCurves.enter);
    }
    final wordmark = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlowLogo(size: 112, color: c.onPrimary, animate: animate, glow: true),
        const SizedBox(height: AppSpacing.md),
        name,
      ],
    );

    return Scaffold(
      backgroundColor: c.primary,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Padding(padding: const EdgeInsets.all(AppSpacing.xs), child: mosaic),
          // Voile café : les photos restent devinables, le wordmark lisible.
          ColoredBox(color: c.primary.withValues(alpha: .72)),
          Center(child: wordmark),
        ],
      ),
    );
  }
}
