import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import '../../core/theme.dart';
import '../../core/widgets/ui.dart';

/// Mémorise que l'onboarding a été vu (une seule fois par installation).
class OnboardingStore {
  const OnboardingStore(this._storage);

  static const _key = 'onboarding_done';
  final FlutterSecureStorage _storage;

  Future<bool> isDone() async => await _storage.read(key: _key) == '1';
  Future<void> markDone() => _storage.write(key: _key, value: '1');
}

final onboardingStoreProvider = Provider<OnboardingStore>((_) => const OnboardingStore(FlutterSecureStorage()));

class _Slide {
  const _Slide(this.eyebrow, this.title, this.text);

  final String eyebrow;
  final String title;
  final String text;
}

const _slides = [
  _Slide(
    'Inspiration',
    'Trouvez le style\nqui vous ressemble',
    'Tresses, coupes, soins, maquillage : les meilleurs salons du Togo, près de chez vous, en photos.',
  ),
  _Slide(
    'Réservation',
    'Votre créneau\nen trois gestes',
    'Choisissez la prestation, le jour et l\'heure. Le créneau est gardé pendant le paiement.',
  ),
  _Slide(
    'Paiement',
    'Payez simplement\nen mobile money',
    'T-Money ou Flooz, confirmation immédiate et rappel avant votre rendez-vous.',
  ),
];

/// Onboarding : mur de photos qui défile lentement (façon Pinterest) au-dessus
/// d'un panneau crème à trois pages.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(onboardingStoreProvider).markDone();
    // Étape suivante : « Où cherchez-vous ? » (CONCEPTION §13).
    if (mounted) context.go('/location');
  }

  void _next() {
    if (_page == _slides.length - 1) {
      _finish();
    } else {
      _pages.nextPage(duration: AppDurations.page, curve: AppCurves.page);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final size = MediaQuery.sizeOf(context);

    return Scaffold(
      backgroundColor: c.bg,
      body: Stack(
        children: [
          // Mur de photos (60 % haut de l'écran), fondu vers le fond en bas.
          Positioned.fill(
            bottom: size.height * .38,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c.bg, c.bg, c.bg.withValues(alpha: 0)],
                stops: const [0, .7, 1],
              ).createShader(r),
              child: const _DriftingWall(),
            ),
          ),
          // Marque
          Positioned(
            top: MediaQuery.paddingOf(context).top + AppSpacing.xs,
            left: AppSpacing.screen,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
              decoration: BoxDecoration(color: c.surface.withValues(alpha: .9), borderRadius: AppRadius.pill),
              child: GlowLockup(size: 26, style: t.titleLarge),
            ),
          ),
          // Passer
          Positioned(
            top: MediaQuery.paddingOf(context).top + AppSpacing.xs,
            right: AppSpacing.screen,
            child: TextButton(
              onPressed: _finish,
              style: TextButton.styleFrom(backgroundColor: c.surface.withValues(alpha: .9)),
              child: const Text('Passer'),
            ),
          ),
          // Panneau texte
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 220,
                      child: PageView.builder(
                        controller: _pages,
                        itemCount: _slides.length,
                        onPageChanged: (p) => setState(() => _page = p),
                        itemBuilder: (_, i) {
                          final s = _slides[i];
                          Widget content = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.eyebrow.toUpperCase(), style: t.labelSmall?.copyWith(color: c.primary)),
                              const SizedBox(height: AppSpacing.xs),
                              Text(s.title, style: t.displaySmall),
                              const SizedBox(height: AppSpacing.sm),
                              Text(s.text, style: t.bodyLarge?.copyWith(color: c.inkMuted)),
                            ],
                          );
                          if (!reduceMotion(context)) {
                            content = content
                                .animate(key: ValueKey(i))
                                .fadeIn(duration: AppDurations.slow, curve: AppCurves.enter)
                                .slideY(begin: .12, end: 0, duration: AppDurations.slow, curve: AppCurves.enter);
                          }
                          return content;
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        for (var i = 0; i < _slides.length; i++)
                          AnimatedContainer(
                            duration: AppDurations.nav,
                            curve: AppCurves.standard,
                            margin: const EdgeInsets.only(right: AppSpacing.xs),
                            width: i == _page ? 28 : 8,
                            height: 8,
                            decoration: BoxDecoration(color: i == _page ? c.ink : c.line, borderRadius: AppRadius.pill),
                          ),
                        const Spacer(),
                        SizedBox(
                          width: 180,
                          child: PillButton(
                            label: _page == _slides.length - 1 ? 'Commencer' : 'Suivant',
                            trailing: IconsaxPlusLinear.arrow_right,
                            onPressed: _next,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Trois colonnes de photos qui défilent en continu, en sens alternés.
class _DriftingWall extends StatefulWidget {
  const _DriftingWall();

  @override
  State<_DriftingWall> createState() => _DriftingWallState();
}

class _DriftingWallState extends State<_DriftingWall> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(vsync: this, duration: AppDurations.drift);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _ctl.stop();
    } else if (!_ctl.isAnimating) {
      _ctl.repeat();
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const all = GlowImages.inspirations;
    final columns = [
      [for (var i = 0; i < all.length; i += 3) all[i]],
      [for (var i = 1; i < all.length; i += 3) all[i]],
      [for (var i = 2; i < all.length; i += 3) all[i]],
    ];
    return LayoutBuilder(
      builder: (context, box) {
        const gap = AppSpacing.xs;
        final w = (box.maxWidth - gap * 4) / 3;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: gap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var k = 0; k < 3; k++) ...[
                if (k > 0) const SizedBox(width: gap),
                SizedBox(
                  width: w,
                  height: box.maxHeight,
                  child: ClipRect(
                    child: AnimatedBuilder(
                      animation: CurvedAnimation(parent: _ctl, curve: AppCurves.linear),
                      builder: (_, child) {
                        final colHeight = columns[k].fold<double>(0, (h, it) => h + w / it.ratio + gap);
                        // Colonnes 0 et 2 montent, colonne 1 descend ; la liste est doublée pour boucler.
                        final p = _ctl.value * colHeight;
                        final dy = k.isOdd ? p - colHeight : -p;
                        return OverflowBox(
                          alignment: Alignment.topCenter,
                          maxHeight: double.infinity,
                          child: Transform.translate(offset: Offset(0, dy), child: child),
                        );
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final it in [...columns[k], ...columns[k]])
                            Padding(
                              padding: const EdgeInsets.only(bottom: gap),
                              child: SizedBox(
                                width: w,
                                height: w / it.ratio,
                                child: GlowAssetPhoto(it.asset, radius: AppRadius.content, decodeWidth: w),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
