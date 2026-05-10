import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // Master timeline: 5 seconds total
  late AnimationController _master;

  // Bus enter  → 0.00–0.18
  late Animation<double> _busEnter;
  // Bus parked → 0.18–0.58  (wheel keeps spinning, handled by _wheel)
  // Bus exit   → 0.58–0.76
  late Animation<double> _busExit;
  // Wheel spin (continuous)
  late AnimationController _wheel;
  // Logo fade
  late Animation<double> _logoFade;
  // Speed-line pulse (loops while moving)
  late AnimationController _lines;

  static const double _busW = 110;
  static const double _busH = 40;

  @override
  void initState() {
    super.initState();

    _master = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5000),
    );

    _busEnter = CurvedAnimation(
      parent: _master,
      curve: const Interval(0.00, 0.18, curve: Curves.easeOutCubic),
    );

    _busExit = CurvedAnimation(
      parent: _master,
      curve: const Interval(0.58, 0.76, curve: Curves.easeInCubic),
    );

    _logoFade = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 10),
      TweenSequenceItem(tween: ConstantTween(1), weight: 80),
      TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 10),
    ]).animate(_master);

    _wheel = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    )..repeat();

    _lines = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    )..repeat();

    _master.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        // Remove the native splash so the transition to Home is smooth
        FlutterNativeSplash.remove();
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (_, a, __) => const HomeScreen(),
            transitionsBuilder: (_, a, __, child) =>
                FadeTransition(opacity: a, child: child),
            transitionDuration: const Duration(milliseconds: 400),
          ),
        );
      }
    });

    _master.forward();
  }

  @override
  void dispose() {
    _master.dispose();
    _wheel.dispose();
    _lines.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF6FBF6),
      body: Stack(
        children: [
          // Road strip
          Align(
            alignment: const Alignment(0, 0.18),
            child: Container(
              height: 22,
              width: double.infinity,
              color: const Color(0xFFEAF3EA),
              child: Center(
                child: CustomPaint(
                  size: Size(size.width, 22),
                  painter: _DashPainter(),
                ),
              ),
            ),
          ),

          // Bus
          AnimatedBuilder(
            animation: Listenable.merge([_master, _wheel, _lines]),
            builder: (_, __) {
              final enterFraction = _busEnter.value;
              final exitFraction = _busExit.value;
              final parkedX = (size.width - _busW) / 2;
              const startX = -_busW - 20;
              final endX = size.width + 20;

              double busX;
              bool moving = false;

              if (_master.value < 0.18) {
                busX = startX + enterFraction * (parkedX - startX);
                moving = true;
              } else if (_master.value < 0.58) {
                busX = parkedX;
              } else if (_master.value < 0.76) {
                busX = parkedX + exitFraction * (endX - parkedX);
                moving = true;
              } else {
                busX = endX;
              }

              final busY = size.height / 2 - _busH / 2 - 30;
              final wheelAngle = _wheel.value * 2 * pi;

              return Positioned(
                left: busX,
                top: busY,
                child: _BusWidget(
                  width: _busW,
                  height: _busH,
                  wheelAngle: wheelAngle,
                  showLines: moving,
                  linePulse: _lines.value,
                ),
              );
            },
          ),

          // Logo
          Align(
            alignment: const Alignment(0, 0.72),
            child: FadeTransition(
              opacity: _logoFade,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [
                        Color(0xFF1B5E20),
                        Color(0xFF2E7D32),
                        Color(0xFF76BC21),
                      ],
                    ).createShader(bounds),
                    child: const Text(
                      'E-Bus Xpress',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.italic,
                        color: Colors.white, // masked by shader
                        letterSpacing: -0.5,
                        height: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'K A M P A L A  ·  U G A N D A',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF81A881),
                      letterSpacing: 1.5,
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

// ── Bus widget ────────────────────────────────────────────────────
class _BusWidget extends StatelessWidget {
  final double width, height, wheelAngle, linePulse;
  final bool showLines;

  const _BusWidget({
    required this.width,
    required this.height,
    required this.wheelAngle,
    required this.showLines,
    required this.linePulse,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height + 20), // extra for wheels
      painter: _BusPainter(
        wheelAngle: wheelAngle,
        showLines: showLines,
        linePulse: linePulse,
      ),
    );
  }
}

class _BusPainter extends CustomPainter {
  final double wheelAngle, linePulse;
  final bool showLines;

  _BusPainter({
    required this.wheelAngle,
    required this.showLines,
    required this.linePulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height - 20;
    final paint = Paint()..isAntiAlias = true;

    // ── Speed lines ──────────────────────────────────────────────
    if (showLines) {
      const lineData = [
        (10.0, 48.0, 2.0, 0.55),
        (20.0, 70.0, 3.0, 0.75),
        (32.0, 54.0, 2.0, 0.60),
        (44.0, 38.0, 1.5, 0.45),
      ];
      for (final (dy, ml, lw, la) in lineData) {
        final pulse =
            0.45 + 0.55 * ((sin(linePulse * 2 * pi + dy * 0.1) + 1) / 2);
        paint
          ..color = const Color(0xFF4CAF50).withValues(alpha: la * pulse)
          ..strokeWidth = lw
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        canvas.drawLine(Offset(-ml * pulse - 2, dy), Offset(-2, dy), paint);
      }
    }

    // ── Body ──────────────────────────────────────────────────────
    paint.style = PaintingStyle.fill;
    paint.color = const Color(0xFF2E7D32);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 8, w, h - 8),
        const Radius.circular(8),
      ),
      paint,
    );

    // Roof strip
    paint.color = const Color(0xFF1B5E20);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(4, 0, w - 8, 16),
        const Radius.circular(6),
      ),
      paint,
    );

    // Lower skirt
    paint.color = const Color(0xFF388E3C);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(4, h - 18, w - 8, 16),
        const Radius.circular(4),
      ),
      paint,
    );

    // Divider line
    paint.color = Colors.black.withValues(alpha: 0.12);
    canvas.drawRect(Rect.fromLTWH(4, h - 22, w - 8, 3), paint);

    // ── Windows ───────────────────────────────────────────────────
    for (int i = 0; i < 3; i++) {
      final wx = 6.0 + i * (w / 3 - 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(wx, 15, w / 3 - 8, 22),
          const Radius.circular(4),
        ),
        paint
          ..color = const Color(0xFFDCEEFD).withValues(alpha: 0.92)
          ..style = PaintingStyle.fill,
      );
      // Reflection
      paint.color = Colors.white.withValues(alpha: 0.48);
      canvas.drawRect(Rect.fromLTWH(wx + 2, 17, 12, 9), paint);
    }
    // Front window
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w - 21, 14, 17, 20),
        const Radius.circular(4),
      ),
      paint
        ..color = const Color(0xFFDCEEFD).withValues(alpha: 0.92)
        ..style = PaintingStyle.fill,
    );

    // Front light
    paint.color = const Color(0xFFFFF9C4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w - 4, 36, 4, 12),
        const Radius.circular(2),
      ),
      paint,
    );

    // Side label
    final tp = TextPainter(
      text: const TextSpan(
        text: 'E-BUS XPRESS',
        style: TextStyle(
          color: Colors.white,
          fontSize: 7,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(7, h - 14));

    // ── Wheels ────────────────────────────────────────────────────
    _drawWheel(canvas, 36, h + 14);
    _drawWheel(canvas, w - 36, h + 14);
  }

  void _drawWheel(Canvas canvas, double cx, double cy) {
    final paint = Paint()..isAntiAlias = true;
    const r = 13.0;

    // Tyre
    paint.color = const Color(0xFF263226);
    canvas.drawCircle(Offset(cx, cy), r, paint);

    // Rim
    paint.color = const Color(0xFFB0BDB0);
    canvas.drawCircle(Offset(cx, cy), r * 0.65, paint);

    // Spokes
    paint
      ..color = const Color(0xFF4A5A4A)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (int i = 0; i < 5; i++) {
      final angle = wheelAngle + i * (2 * pi / 5);
      canvas.drawLine(
        Offset(cx + cos(angle) * r * 0.18, cy + sin(angle) * r * 0.18),
        Offset(cx + cos(angle) * r * 0.58, cy + sin(angle) * r * 0.58),
        paint,
      );
    }

    // Hub
    paint
      ..color = const Color(0xFFEAF3EA)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, cy), r * 0.2, paint);
  }

  @override
  bool shouldRepaint(_BusPainter old) =>
      old.wheelAngle != wheelAngle ||
      old.showLines != showLines ||
      old.linePulse != linePulse;
}

// ── Dashed road centre line ────────────────────────────────────────
class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF78B478).withValues(alpha: 0.3)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(x + 14, size.height / 2),
        paint,
      );
      x += 24;
    }
  }

  @override
  bool shouldRepaint(_) => false;
}
