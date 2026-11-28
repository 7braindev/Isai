// splash_screen.dart
// ISAI Music - Clean, Premium Flash Page
// Features: Glowing neon logo, brand typography, and "P O W E R E D   B Y   J E E V A" footer

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/local_storage_service.dart';
import '../../theme/app_theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeIn;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _exitFade;

  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    // Fast, responsive 2.2-second flash screen
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    // Smooth elegant entry
    _fadeIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOutCubic),
    );

    _scaleAnimation = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    // Smooth exit
    _exitFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.88, 1.0, curve: Curves.easeIn),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _navigateToNext();
      }
    });

    _controller.forward();
  }

  void _navigateToNext() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;

    final user = FirebaseAuth.instance.currentUser;
    final profile = LocalStorageService.instance.getUserProfile();
    final isLoggedIn = user != null || (profile != null && profile.isLoggedIn);

    if (isLoggedIn) {
      context.go('/home');
    } else {
      context.go('/login');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const double logoWidth = 190.0;
    const double logoHeight = 240.0;

    return Scaffold(
      backgroundColor: AppTheme.mainBackground,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _navigateToNext, // Tap anywhere to skip
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            // Subtle ambient breathing float
            final hoverOffset = math.sin(t * math.pi * 2.5) * 4.0;

            return FadeTransition(
              opacity: _exitFade,
              child: Stack(
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: [
                  // ── 1. Cosmic Deep Background Glow ──────────────────
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: 1.15,
                          colors: [
                            AppTheme.elevatedCard,
                            AppTheme.secondaryBackground,
                            AppTheme.mainBackground,
                          ],
                        ),
                      ),
                    ),
                  ),

                  // ── 2. Subtle Cosmic Nebula Stars ───────────────────
                  CustomPaint(
                    size: Size.infinite,
                    painter: _AmbientStardustPainter(),
                  ),

                  // ── 3. Main Center Logo & Brand Identity ────────────
                  Center(
                    child: FadeTransition(
                      opacity: _fadeIn,
                      child: ScaleTransition(
                        scale: _scaleAnimation,
                        child: Transform.translate(
                          offset: Offset(0, -30 + hoverOffset),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Glowing Neon Musical Note Logo
                              Container(
                                width: logoWidth,
                                height: logoHeight,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppTheme.primaryPurple.withValues(alpha: 0.45),
                                      blurRadius: 65,
                                      spreadRadius: 8,
                                    ),
                                    BoxShadow(
                                      color: AppTheme.secondaryNeonPink.withValues(alpha: 0.35),
                                      blurRadius: 75,
                                      spreadRadius: 6,
                                    ),
                                    BoxShadow(
                                      color: AppTheme.accentOrange.withValues(alpha: 0.25),
                                      blurRadius: 55,
                                      spreadRadius: 4,
                                    ),
                                  ],
                                ),
                                child: Image.asset(
                                  'assets/images/logo.png',
                                  width: logoWidth,
                                  height: logoHeight,
                                  fit: BoxFit.contain,
                                ),
                              ),

                              const SizedBox(height: 24),

                              // "I S A I" Brand Typography
                              Text(
                                'I S A I',
                                style: TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 8.0,
                                  foreground: Paint()
                                    ..shader = const LinearGradient(
                                      colors: [
                                        Colors.white,
                                        AppTheme.primaryPurple,
                                        AppTheme.secondaryNeonPink,
                                      ],
                                      stops: [0.0, 0.45, 1.0],
                                    ).createShader(
                                      const Rect.fromLTWH(0, 0, 200, 40),
                                    ),
                                  shadows: [
                                    BoxShadow(
                                      color: AppTheme.primaryPurple.withValues(alpha: 0.6),
                                      blurRadius: 24,
                                      spreadRadius: 4,
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 8),

                              // Slogan: "• M U S I C   L I V E S   H E R E •"
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppTheme.primaryPurple,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'M U S I C   L I V E S   H E R E',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.secondaryText,
                                      letterSpacing: 3.2,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppTheme.secondaryNeonPink,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ── 4. Bottom Footer: Progress & "powered by JEEVA" ─
                  Positioned(
                    bottom: 48,
                    left: 20,
                    right: 20,
                    child: FadeTransition(
                      opacity: _fadeIn,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Sleek Sunset Pink Loading Bar
                          SizedBox(
                            width: 140,
                            height: 2.5,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: t,
                                backgroundColor: AppTheme.borderAndDivider,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AppTheme.secondaryNeonPink,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 22),

                          // Powered by J E E V A
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 4,
                                height: 4,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppTheme.primaryPurple,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'P O W E R E D   B Y   J E E V A',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 3.5,
                                  foreground: Paint()
                                    ..shader = const LinearGradient(
                                      colors: [
                                        AppTheme.accentOrange,
                                        AppTheme.secondaryNeonPink,
                                        AppTheme.primaryPurple,
                                      ],
                                    ).createShader(
                                      const Rect.fromLTWH(0, 0, 240, 24),
                                    ),
                                  shadows: [
                                    BoxShadow(
                                      color: AppTheme.secondaryNeonPink.withValues(alpha: 0.45),
                                      blurRadius: 16,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 4,
                                height: 4,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppTheme.secondaryNeonPink,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Subtle Ambient Stardust Background Painter
// ─────────────────────────────────────────────────────────────────────────────
class _AmbientStardustPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(777);
    const starCount = 30;

    for (int i = 0; i < starCount; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final r = 0.8 + (random.nextDouble() * 1.4);
      final alpha = 0.15 + (random.nextDouble() * 0.35);

      final paint = Paint()
        ..color = (i % 2 == 0 ? const Color(0xFFA855F7) : const Color(0xFFC7D2FE))
            .withValues(alpha: alpha)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
