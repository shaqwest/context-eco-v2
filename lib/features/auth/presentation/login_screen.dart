import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../data/auth_repository.dart';

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//  LOGIN SCREEN — Onboarding swipe flow + Google Sign-In
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  late final PageController _pageCtrl;
  int _currentPage = 0;
  bool _isLoading = false;

  // Ambient orb background
  late final AnimationController _orbCtrl;

  // Per-page illustration animation controllers (pages 0–3)
  late final List<AnimationController> _illustrationCtrls;

  // Content entrance animation
  late final AnimationController _entranceCtrl;

  static const _totalPages = 5; // 4 onboarding + 1 sign-in

  // ── Onboarding data ────────────────────────────────────────────────────────
  static const _titles = [
    'Context App',
    'Tired of Searching?',
    'Save & Never Lose',
    'Start Your Journey',
  ];

  static const _subtitles = [
    'Your link manager to go',
    'Tired of looking for that link\nyou saved months ago?',
    'Save links and never\nlose them again',
    'Start your journey now',
  ];

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController();

    _orbCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat(reverse: true);

    _illustrationCtrls = List.generate(4, (i) {
      return AnimationController(
        vsync: this,
        duration: Duration(seconds: 3 + i),
      )..repeat(reverse: true);
    });

    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _orbCtrl.dispose();
    for (final c in _illustrationCtrls) {
      c.dispose();
    }
    _entranceCtrl.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    _pageCtrl.animateToPage(
      page,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
    );
  }

  Future<void> _handleSignIn() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sign-in failed: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final size = MediaQuery.of(context).size;
    final isSignInPage = _currentPage == _totalPages - 1;

    return Scaffold(
      backgroundColor: cs.surface,
      body: Stack(
        children: [
          // ── Ambient orb background ───────────────────────────────────────
          AnimatedBuilder(
            animation: _orbCtrl,
            builder: (_, __) => CustomPaint(
              size: size,
              painter: _OrbPainter(
                t: _orbCtrl.value,
                primaryColor: cs.primary,
                tertiaryColor: cs.tertiary,
              ),
            ),
          ),

          // ── PageView ─────────────────────────────────────────────────────
          PageView(
            controller: _pageCtrl,
            onPageChanged: (i) => setState(() => _currentPage = i),
            physics: const BouncingScrollPhysics(),
            children: [
              for (int i = 0; i < 4; i++)
                _OnboardingPage(
                  index: i,
                  title: _titles[i],
                  subtitle: _subtitles[i],
                  animCtrl: _illustrationCtrls[i],
                  colorScheme: cs,
                ),
              _SignInPage(
                isLoading: _isLoading,
                onSignIn: _handleSignIn,
                colorScheme: cs,
              ),
            ],
          ),

          // ── Skip button (top-right, hidden on sign-in page) ──────────────
          if (!isSignInPage)
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              right: 20,
              child: FadeTransition(
                opacity: _entranceCtrl,
                child: TextButton(
                  onPressed: () => _goToPage(_totalPages - 1),
                  child: Text(
                    'Skip',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),

          // ── Bottom bar: dots + Next/Get Started button ───────────────────
          if (!isSignInPage)
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.of(context).padding.bottom + 32,
              child: FadeTransition(
                opacity: _entranceCtrl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Dot indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _totalPages - 1, // only 4 dots for onboarding
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: _currentPage == i ? 28 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            color: _currentPage == i
                                ? cs.primary
                                : cs.primary.withValues(alpha: 0.2),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Next / Get Started button
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: () => _goToPage(_currentPage + 1),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: cs.primary,
                            foregroundColor: cs.onPrimary,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            _currentPage == 3 ? 'Get Started' : 'Next',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//  ONBOARDING PAGE — illustration + title + subtitle
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _OnboardingPage extends StatelessWidget {
  final int index;
  final String title;
  final String subtitle;
  final AnimationController animCtrl;
  final ColorScheme colorScheme;

  const _OnboardingPage({
    required this.index,
    required this.title,
    required this.subtitle,
    required this.animCtrl,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          children: [
            const Spacer(flex: 1),

            // Illustration area
            SizedBox(
              height: 280,
              child: AnimatedBuilder(
                animation: animCtrl,
                builder: (_, __) => CustomPaint(
                  size: const Size(280, 280),
                  painter: _illustrationPainter(
                    index,
                    animCtrl.value,
                    colorScheme,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 48),

            // Title
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 16),

            // Subtitle
            Text(
              subtitle,
              style: GoogleFonts.inter(
                fontSize: 16,
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w400,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),

            const Spacer(flex: 3),
          ],
        ),
      ),
    );
  }

  CustomPainter _illustrationPainter(
    int idx,
    double t,
    ColorScheme cs,
  ) {
    switch (idx) {
      case 0:
        return _LinkNetworkPainter(t: t, cs: cs);
      case 1:
        return _SearchPainter(t: t, cs: cs);
      case 2:
        return _ShieldPainter(t: t, cs: cs);
      case 3:
        return _RocketPainter(t: t, cs: cs);
      default:
        return _LinkNetworkPainter(t: t, cs: cs);
    }
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//  SIGN-IN PAGE (page 4)
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _SignInPage extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onSignIn;
  final ColorScheme colorScheme;

  const _SignInPage({
    required this.isLoading,
    required this.onSignIn,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Spacer(flex: 2),

            // Title
            ShaderMask(
              shaderCallback: (bounds) => LinearGradient(
                colors: [
                  colorScheme.primary,
                  Color.lerp(colorScheme.primary, colorScheme.tertiary, 0.6)!,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ).createShader(bounds),
              child: Text(
                "Let's Get\nStarted",
                style: GoogleFonts.poppins(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.1,
                  letterSpacing: -0.5,
                ),
              ),
            ),

            const SizedBox(height: 12),

            Text(
              'Welcome to Context',
              style: GoogleFonts.inter(
                fontSize: 16,
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w400,
                height: 1.4,
              ),
            ),

            const Spacer(flex: 2),

            // App logo
            Center(
              child: Image.asset(
                'assets/icon/logo.png',
                width: 80,
                height: 80,
              ),
            ),

            const Spacer(flex: 2),

            // Google sign-in button
            _GoogleSignInButton(
              isLoading: isLoading,
              onPressed: onSignIn,
              colorScheme: colorScheme,
            ),

            const SizedBox(height: 24),

            // Divider
            Row(
              children: [
                Expanded(
                  child: Divider(color: colorScheme.outlineVariant),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'or',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(color: colorScheme.outlineVariant),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Greyed out other sign-in options
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _GreyedOutSocialButton(
                  icon: Icons.apple,
                  colorScheme: colorScheme,
                ),
                const SizedBox(width: 20),
                _GreyedOutSocialButton(
                  icon: Icons.email_outlined,
                  colorScheme: colorScheme,
                ),
              ],
            ),

            const SizedBox(height: 16),

            Center(
              child: Text(
                'More sign-in options coming soon',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: colorScheme.outlineVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),

            const Spacer(flex: 1),

            // Version
            Center(
              child: Text(
                'v1.1.0',
                style: TextStyle(
                  color: colorScheme.outlineVariant,
                  fontSize: 11,
                  letterSpacing: 0.5,
                ),
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// ── Greyed-out social button ────────────────────────────────────────────────

class _GreyedOutSocialButton extends StatelessWidget {
  final IconData icon;
  final ColorScheme colorScheme;

  const _GreyedOutSocialButton({
    required this.icon,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      ),
      child: Icon(
        icon,
        size: 26,
        color: colorScheme.outlineVariant,
      ),
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//  GOOGLE SIGN-IN BUTTON (preserved from original, slightly refined)
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _GoogleSignInButton extends StatefulWidget {
  final bool isLoading;
  final VoidCallback onPressed;
  final ColorScheme colorScheme;

  const _GoogleSignInButton({
    required this.isLoading,
    required this.onPressed,
    required this.colorScheme,
  });

  @override
  State<_GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends State<_GoogleSignInButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scale = Tween(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _press, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = widget.colorScheme;

    return ScaleTransition(
      scale: _scale,
      child: GestureDetector(
        onTapDown: (_) => _press.forward(),
        onTapUp: (_) {
          _press.reverse();
          if (!widget.isLoading) widget.onPressed();
        },
        onTapCancel: () => _press.reverse(),
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                cs.primary,
                Color.lerp(cs.primary, cs.tertiary, 0.45)!,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: cs.primary.withValues(alpha: 0.35),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: widget.isLoading
              ? Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: cs.onPrimary,
                    ),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Google "G" logo
                    Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          'G',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF4285F4),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Continue with Google',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: cs.onPrimary,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//  CUSTOM PAINTERS — Animated Illustrations
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

// ── Page 0: Link Network — Connected nodes floating ─────────────────────────

class _LinkNetworkPainter extends CustomPainter {
  final double t;
  final ColorScheme cs;

  _LinkNetworkPainter({required this.t, required this.cs});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    // Define node positions with gentle floating
    final nodes = <Offset>[
      Offset(cx, cy - 60 + math.sin(t * math.pi) * 12),
      Offset(cx - 80 + math.cos(t * math.pi * 0.7) * 8,
          cy + 30 + math.sin(t * math.pi * 1.2) * 10),
      Offset(cx + 85 + math.sin(t * math.pi * 0.9) * 10,
          cy + 20 - math.cos(t * math.pi * 0.8) * 8),
      Offset(cx - 40 + math.cos(t * math.pi * 1.1) * 6,
          cy - 100 + math.sin(t * math.pi) * 8),
      Offset(cx + 50 - math.sin(t * math.pi * 0.6) * 8,
          cy + 80 + math.cos(t * math.pi * 1.3) * 10),
      Offset(cx - 90 + math.sin(t * math.pi * 0.8) * 6,
          cy - 40 - math.cos(t * math.pi) * 6),
      Offset(cx + 100 - math.cos(t * math.pi * 0.5) * 8,
          cy - 60 + math.sin(t * math.pi * 0.7) * 6),
    ];

    // Draw connections
    final linePaint = Paint()
      ..color = cs.primary.withValues(alpha: 0.15)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final connections = [
      [0, 1],
      [0, 2],
      [0, 3],
      [1, 4],
      [2, 4],
      [3, 5],
      [3, 6],
      [5, 1],
      [6, 2],
    ];

    for (final conn in connections) {
      canvas.drawLine(nodes[conn[0]], nodes[conn[1]], linePaint);
    }

    // Draw nodes
    for (int i = 0; i < nodes.length; i++) {
      final isCenter = i == 0;
      final radius = isCenter ? 24.0 : 14.0 + math.sin(t * math.pi + i) * 3;

      // Glow
      canvas.drawCircle(
        nodes[i],
        radius + 8,
        Paint()
          ..color = cs.primary
              .withValues(alpha: 0.08 + math.sin(t * math.pi + i * 0.5) * 0.04),
      );

      // Node circle
      canvas.drawCircle(
        nodes[i],
        radius,
        Paint()
          ..color = isCenter
              ? cs.primary
              : Color.lerp(cs.primary, cs.tertiary, i / nodes.length)!
                  .withValues(alpha: 0.7),
      );

      // Inner icon / dot
      if (isCenter) {
        // Draw a chain link icon in center
        final iconPaint = Paint()
          ..color = cs.onPrimary
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCenter(
              center: nodes[i] + const Offset(-5, 0), width: 14, height: 14),
          -math.pi / 2,
          math.pi,
          false,
          iconPaint,
        );
        canvas.drawArc(
          Rect.fromCenter(
              center: nodes[i] + const Offset(5, 0), width: 14, height: 14),
          math.pi / 2,
          math.pi,
          false,
          iconPaint,
        );
      } else {
        canvas.drawCircle(
          nodes[i],
          4,
          Paint()..color = Colors.white.withValues(alpha: 0.8),
        );
      }
    }

    // Pulsing ring around center node
    final pulseRadius = 30 + t * 20;
    canvas.drawCircle(
      nodes[0],
      pulseRadius,
      Paint()
        ..color = cs.primary.withValues(alpha: 0.12 * (1 - t))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_LinkNetworkPainter old) => old.t != t;
}

// ── Page 1: Magnifying Glass scanning bookmarks ─────────────────────────────

class _SearchPainter extends CustomPainter {
  final double t;
  final ColorScheme cs;

  _SearchPainter({required this.t, required this.cs});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    // Scattered bookmark rectangles
    final bookmarks = <Rect>[
      Rect.fromCenter(center: Offset(cx - 70, cy - 50), width: 50, height: 30),
      Rect.fromCenter(center: Offset(cx + 60, cy - 70), width: 55, height: 28),
      Rect.fromCenter(center: Offset(cx - 40, cy + 50), width: 48, height: 26),
      Rect.fromCenter(center: Offset(cx + 80, cy + 40), width: 52, height: 32),
      Rect.fromCenter(center: Offset(cx + 10, cy - 20), width: 45, height: 24),
      Rect.fromCenter(center: Offset(cx - 80, cy + 10), width: 42, height: 22),
    ];

    final colors = [
      cs.primary.withValues(alpha: 0.15),
      cs.tertiary.withValues(alpha: 0.15),
      cs.primary.withValues(alpha: 0.1),
      cs.tertiary.withValues(alpha: 0.12),
      cs.primary.withValues(alpha: 0.18),
      cs.tertiary.withValues(alpha: 0.1),
    ];

    // "Scanning" magnifying glass position
    final scanX = cx - 30 + math.sin(t * math.pi * 2) * 60;
    final scanY = cy - 10 + math.cos(t * math.pi) * 40;
    final scanCenter = Offset(scanX, scanY);

    // Draw bookmarks  —highlight ones near the glass
    for (int i = 0; i < bookmarks.length; i++) {
      final dist = (bookmarks[i].center - scanCenter).distance;
      final highlighted = dist < 70;
      final rr =
          RRect.fromRectAndRadius(bookmarks[i], const Radius.circular(6));

      canvas.drawRRect(
        rr,
        Paint()
          ..color = highlighted
              ? (i.isEven ? cs.primary : cs.tertiary).withValues(alpha: 0.35)
              : colors[i],
      );

      // "Text" lines inside bookmark
      final linePaint = Paint()
        ..color = (highlighted ? cs.onSurface : cs.onSurfaceVariant)
            .withValues(alpha: highlighted ? 0.5 : 0.15)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        bookmarks[i].topLeft + const Offset(8, 10),
        bookmarks[i].topLeft + Offset(bookmarks[i].width - 12, 10),
        linePaint,
      );
      canvas.drawLine(
        bookmarks[i].topLeft + const Offset(8, 18),
        bookmarks[i].topLeft + Offset(bookmarks[i].width * 0.6, 18),
        linePaint,
      );
    }

    // Magnifying glass
    const glassRadius = 35.0;

    // Glass fill (lens) — subtle tint
    canvas.drawCircle(
      scanCenter,
      glassRadius,
      Paint()..color = cs.primary.withValues(alpha: 0.06),
    );

    // Glass border
    canvas.drawCircle(
      scanCenter,
      glassRadius,
      Paint()
        ..color = cs.primary.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );

    // Handle
    final handleStart = scanCenter +
        Offset(
          math.cos(math.pi / 4) * glassRadius,
          math.sin(math.pi / 4) * glassRadius,
        );
    final handleEnd = handleStart + const Offset(22, 22);
    canvas.drawLine(
      handleStart,
      handleEnd,
      Paint()
        ..color = cs.primary.withValues(alpha: 0.7)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );

    // Glint on glass
    canvas.drawArc(
      Rect.fromCenter(
          center: scanCenter + const Offset(-10, -10), width: 20, height: 20),
      -math.pi * 0.8,
      math.pi * 0.5,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );

    // Question mark floating
    final qX = cx + 70 + math.sin(t * math.pi) * 8;
    final qY = cy - 80 - math.cos(t * math.pi * 0.8) * 10;
    _drawText(
        canvas, '?', Offset(qX, qY), cs.primary.withValues(alpha: 0.5), 28);
  }

  void _drawText(
      Canvas canvas, String text, Offset pos, Color color, double fontSize) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_SearchPainter old) => old.t != t;
}

// ── Page 2: Shield / Vault protecting a bookmark ────────────────────────────

class _ShieldPainter extends CustomPainter {
  final double t;
  final ColorScheme cs;

  _ShieldPainter({required this.t, required this.cs});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    // Shield shape path
    final shieldScale = 1.0 + math.sin(t * math.pi) * 0.03;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(shieldScale);

    final shieldPath = Path()
      ..moveTo(0, -80)
      ..quadraticBezierTo(70, -65, 70, -20)
      ..quadraticBezierTo(70, 50, 0, 85)
      ..quadraticBezierTo(-70, 50, -70, -20)
      ..quadraticBezierTo(-70, -65, 0, -80)
      ..close();

    // Shield glow
    canvas.drawPath(
      shieldPath,
      Paint()
        ..color = cs.primary.withValues(alpha: 0.08)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
    );

    // Shield fill — gradient
    final shieldRect =
        Rect.fromCenter(center: Offset.zero, width: 140, height: 170);
    canvas.drawPath(
      shieldPath,
      Paint()
        ..shader = LinearGradient(
          colors: [
            cs.primary.withValues(alpha: 0.25),
            Color.lerp(cs.primary, cs.tertiary, 0.5)!.withValues(alpha: 0.15),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(shieldRect),
    );

    // Shield border
    canvas.drawPath(
      shieldPath,
      Paint()
        ..color = cs.primary.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Checkmark inside shield
    final checkPaint = Paint()
      ..color = cs.primary
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final checkPath = Path()
      ..moveTo(-18, 5)
      ..lineTo(-5, 18)
      ..lineTo(20, -10);

    canvas.drawPath(checkPath, checkPaint);

    canvas.restore();

    // Floating lock particles around shield
    for (int i = 0; i < 6; i++) {
      final angle = (i / 6) * math.pi * 2 + t * math.pi * 0.5;
      final r = 100 + math.sin(t * math.pi + i) * 10;
      final px = cx + math.cos(angle) * r;
      final py = cy + math.sin(angle) * r;
      final alpha = 0.15 + math.sin(t * math.pi + i * 1.2) * 0.1;

      canvas.drawCircle(
        Offset(px, py),
        5,
        Paint()..color = cs.primary.withValues(alpha: alpha),
      );
    }

    // Small bookmark icon above shield
    final bmX = cx;
    final bmY = cy - 110 + math.sin(t * math.pi * 1.2) * 6;
    final bmPath = Path()
      ..moveTo(bmX - 10, bmY - 12)
      ..lineTo(bmX - 10, bmY + 12)
      ..lineTo(bmX, bmY + 4)
      ..lineTo(bmX + 10, bmY + 12)
      ..lineTo(bmX + 10, bmY - 12)
      ..close();

    canvas.drawPath(
      bmPath,
      Paint()..color = cs.tertiary.withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(_ShieldPainter old) => old.t != t;
}

// ── Page 3: Rocket launch with particles ────────────────────────────────────

class _RocketPainter extends CustomPainter {
  final double t;
  final ColorScheme cs;

  _RocketPainter({required this.t, required this.cs});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    // Rocket body position  (floats upward gently)
    final rocketY = cy - 10 - math.sin(t * math.pi) * 15;
    final rocketX = cx;

    canvas.save();
    canvas.translate(rocketX, rocketY);

    // Flame / exhaust trail
    final rng = math.Random(42);
    for (int i = 0; i < 12; i++) {
      final flameT = (t * 3 + i * 0.15) % 1.0;
      final spreadX = (rng.nextDouble() - 0.5) * 30 * flameT;
      final spreadY = 50 + flameT * 60;
      final radius = (1 - flameT) * 8;
      final color = Color.lerp(
        const Color(0xFFFF6B35),
        cs.tertiary.withValues(alpha: 0.0),
        flameT,
      )!;
      canvas.drawCircle(
        Offset(spreadX, spreadY),
        radius,
        Paint()..color = color,
      );
    }

    // Rocket body
    final bodyPath = Path()
      ..moveTo(0, -55) // nose
      ..quadraticBezierTo(20, -30, 18, 20)
      ..lineTo(10, 40)
      ..lineTo(-10, 40)
      ..lineTo(-18, 20)
      ..quadraticBezierTo(-20, -30, 0, -55)
      ..close();

    // Body gradient
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = LinearGradient(
          colors: [cs.primary, Color.lerp(cs.primary, cs.tertiary, 0.4)!],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(const Rect.fromLTWH(-20, -55, 40, 95)),
    );

    // Window
    canvas.drawCircle(
      const Offset(0, -15),
      9,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.drawCircle(
      const Offset(0, -15),
      6,
      Paint()..color = cs.primary.withValues(alpha: 0.3),
    );

    // Fins
    final finPaint = Paint()
      ..color =
          Color.lerp(cs.primary, cs.tertiary, 0.6)!.withValues(alpha: 0.8);
    // Left fin
    final leftFin = Path()
      ..moveTo(-18, 20)
      ..lineTo(-30, 45)
      ..lineTo(-10, 40)
      ..close();
    canvas.drawPath(leftFin, finPaint);
    // Right fin
    final rightFin = Path()
      ..moveTo(18, 20)
      ..lineTo(30, 45)
      ..lineTo(10, 40)
      ..close();
    canvas.drawPath(rightFin, finPaint);

    // Nose tip highlight
    canvas.drawCircle(
      const Offset(-4, -42),
      3,
      Paint()..color = Colors.white.withValues(alpha: 0.3),
    );

    canvas.restore();

    // Stars / sparkles around
    for (int i = 0; i < 8; i++) {
      final angle = (i / 8) * math.pi * 2;
      final dist = 110 + math.sin(t * math.pi * 2 + i) * 20;
      final sx = cx + math.cos(angle + t * 0.5) * dist;
      final sy = cy + math.sin(angle + t * 0.5) * dist;
      final starAlpha = 0.3 + math.sin(t * math.pi * 3 + i * 1.5) * 0.2;
      final starSize = 2.5 + math.sin(t * math.pi * 2 + i) * 1.5;

      // 4-point star
      _drawStar(canvas, Offset(sx, sy), starSize,
          cs.primary.withValues(alpha: starAlpha));
    }
  }

  void _drawStar(Canvas canvas, Offset center, double size, Color color) {
    final paint = Paint()..color = color;
    // Horizontal line
    canvas.drawLine(
      center - Offset(size, 0),
      center + Offset(size, 0),
      paint..strokeWidth = 1.5,
    );
    // Vertical line
    canvas.drawLine(
      center - Offset(0, size),
      center + Offset(0, size),
      paint..strokeWidth = 1.5,
    );
    // Center dot
    canvas.drawCircle(center, 1.5, paint);
  }

  @override
  bool shouldRepaint(_RocketPainter old) => old.t != t;
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//  AMBIENT ORB BACKGROUND (preserved from original)
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _OrbPainter extends CustomPainter {
  final double t;
  final Color primaryColor;
  final Color tertiaryColor;

  const _OrbPainter({
    required this.t,
    required this.primaryColor,
    required this.tertiaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Top-right orb
    final x1 = size.width * 0.75 + math.sin(t * math.pi) * 30;
    final y1 = size.height * 0.18 + math.cos(t * math.pi) * 20;
    canvas.drawCircle(
      Offset(x1, y1),
      size.width * 0.52,
      Paint()
        ..shader = RadialGradient(
          colors: [
            primaryColor.withValues(alpha: 0.13),
            primaryColor.withValues(alpha: 0.0),
          ],
        ).createShader(
            Rect.fromCircle(center: Offset(x1, y1), radius: size.width * 0.52)),
    );

    // Bottom-left orb
    final x2 = size.width * 0.2 + math.cos(t * math.pi) * 20;
    final y2 = size.height * 0.85 - math.sin(t * math.pi) * 30;
    canvas.drawCircle(
      Offset(x2, y2),
      size.width * 0.48,
      Paint()
        ..shader = RadialGradient(
          colors: [
            tertiaryColor.withValues(alpha: 0.12),
            tertiaryColor.withValues(alpha: 0.0),
          ],
        ).createShader(
            Rect.fromCircle(center: Offset(x2, y2), radius: size.width * 0.48)),
    );
  }

  @override
  bool shouldRepaint(_OrbPainter old) =>
      old.t != t ||
      old.primaryColor != primaryColor ||
      old.tertiaryColor != tertiaryColor;
}
