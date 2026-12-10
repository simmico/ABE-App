import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/config/brand_config.dart';

/// Production animated splash screen for Glossit.
///
/// Renders a right-handed phone-grip illustration on a proportional 306 x 652
/// logical canvas with five sculpted almond nails anchored cleanly to the true
/// left and right viewport edges. A Warm Champagne and Deep Espresso polish
/// brush sweeps 1:1 across each nail from cuticle to tip before revealing the
/// statement centre monogram and bottom wordmark.
class GlossitSplashScreen extends StatefulWidget {
  const GlossitSplashScreen({
    super.key,
    this.onFinished,
    this.duration = const Duration(milliseconds: 3550),
    this.brandName = 'Glossit',
  });

  /// Invoked once when the splash choreography completes, or immediately after
  /// the first frame when reduced motion is enabled.
  final VoidCallback? onFinished;

  /// Total duration of the animated choreography (defaults to 3.55 seconds).
  final Duration duration;

  /// Brand wordmark rendered at the base of the splash screen.
  final String brandName;

  @override
  State<GlossitSplashScreen> createState() => _GlossitSplashScreenState();
}

class _GlossitSplashScreenState extends State<GlossitSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _hasStarted = false;
  bool _didNotifyFinished = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..addStatusListener(_handleStatusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      if (_controller.value != 1.0) {
        _controller.value = 1.0;
      }
      _hasStarted = true;
      _notifyFinishedPostFrame();
      return;
    }

    if (!_hasStarted) {
      _hasStarted = true;
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant GlossitSplashScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _notifyFinished();
    }
  }

  void _notifyFinishedPostFrame() {
    if (_didNotifyFinished) return;
    _didNotifyFinished = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFinished?.call();
    });
  }

  void _notifyFinished() {
    if (_didNotifyFinished || !mounted) return;
    _didNotifyFinished = true;
    widget.onFinished?.call();
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final monogramChar = widget.brandName.trim().isNotEmpty
        ? widget.brandName.trim().substring(0, 1).toUpperCase()
        : 'G';

    return Semantics(
      label: '${widget.brandName} splash screen',
      container: true,
      child: Scaffold(
        key: const Key('glossit_splash_screen'),
        backgroundColor: BrandConfig.bgCream,
        body: AnimatedBuilder(
          animation: _controller,
          builder: (BuildContext context, Widget? child) {
            final t = _controller.value;
            final seconds = t * GlossitSplashPainter.referenceDurationSeconds;
            final wordmarkRaw = GlossitSplashPainter.intervalProgress(
              seconds,
              2.95,
              3.45,
            );
            final wordmarkEase = Curves.easeOutCubic.transform(wordmarkRaw);

            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                CustomPaint(
                  key: const Key('glossit_splash_canvas'),
                  painter: GlossitSplashPainter(
                    progress: t,
                    monogram: monogramChar,
                  ),
                  size: Size.infinite,
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 34),
                      child: Opacity(
                        opacity: wordmarkEase,
                        child: Transform.translate(
                          offset: Offset(0, (1.0 - wordmarkEase) * 16.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                widget.brandName,
                                key: const Key('glossit_splash_wordmark'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'Alex Brush',
                                  fontFamilyFallback: <String>[
                                    BrandConfig.headingFontFamily,
                                    'Georgia',
                                    'serif',
                                  ],
                                  fontStyle: FontStyle.normal,
                                  fontSize: 58,
                                  height: 1.05,
                                  color: BrandConfig.espresso,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'VERIFIED BEAUTY STUDIOS',
                                key: Key('glossit_splash_subtitle'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: BrandConfig.bodyFontFamily,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 2.8,
                                  color: BrandConfig.champagne,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Immutable specification for a single gripping finger and its sculpted almond
/// nail on the 306 x 652 logical design canvas.
class _FingerSpec {
  const _FingerSpec({
    required this.edgeY,
    required this.angleDeg,
    required this.fingerH,
    required this.nailH,
    required this.nailLen,
    required this.cuticleX,
    required this.polishColor,
    required this.isRightEdge,
  });

  final double edgeY;
  final double angleDeg;
  final double fingerH;
  final double nailH;
  final double nailLen;
  final double cuticleX;
  final Color polishColor;
  final bool isRightEdge;

  double get angleRad => angleDeg * math.pi / 180.0;
}

/// Custom painter rendering the background gradient, five edge-anchored fingers
/// with sculpted almond nails, animated 1:1 polish brush, and statement centre
/// monogram with sparkle glints.
class GlossitSplashPainter extends CustomPainter {
  const GlossitSplashPainter({
    required this.progress,
    this.monogram = 'G',
  });

  /// Normalised animation progress in `[0.0, 1.0]`.
  final double progress;

  /// Single character rendered in the open centre pocket between fingers.
  final String monogram;

  static const double designWidth = 306.0;
  static const double designHeight = 652.0;
  static const double referenceDurationSeconds = 3.55;

  static const Color _bgMid = Color(0xFFF6ECEA);
  static const Color _bgBottom = Color(0xFFF2E3E5);

  static const List<_FingerSpec> _fingers = <_FingerSpec>[
    _FingerSpec(
      edgeY: 146.0,
      angleDeg: -7.0,
      fingerH: 54.0,
      nailH: 42.0,
      nailLen: 76.0,
      cuticleX: 24.0,
      polishColor: Color(0xFFC79F85), // Warm Champagne
      isRightEdge: false,
    ),
    _FingerSpec(
      edgeY: 224.0,
      angleDeg: 0.0,
      fingerH: 56.0,
      nailH: 44.0,
      nailLen: 82.0,
      cuticleX: 26.0,
      polishColor: Color(0xFFC87D87), // Signature Dusty Rose
      isRightEdge: false,
    ),
    _FingerSpec(
      edgeY: 304.0,
      angleDeg: 6.0,
      fingerH: 54.0,
      nailH: 42.0,
      nailLen: 78.0,
      cuticleX: 24.0,
      polishColor: Color(0xFF99515C), // Deep Berry Rose
      isRightEdge: false,
    ),
    _FingerSpec(
      edgeY: 378.0,
      angleDeg: 11.0,
      fingerH: 46.0,
      nailH: 36.0,
      nailLen: 68.0,
      cuticleX: 20.0,
      polishColor: Color(0xFF36292C), // Deep Espresso Noir
      isRightEdge: false,
    ),
    _FingerSpec(
      edgeY: 186.0,
      angleDeg: 144.0,
      fingerH: 64.0,
      nailH: 48.0,
      nailLen: 72.0,
      cuticleX: 18.0,
      polishColor: Color(0xFFEABFC6), // Soft Blush Milk
      isRightEdge: true,
    ),
  ];

  /// Maps [seconds] linearly into `[0.0, 1.0]` over `[start, end]`.
  static double intervalProgress(double seconds, double start, double end) {
    if (seconds <= start) return 0.0;
    if (seconds >= end) return 1.0;
    return (seconds - start) / (end - start);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final clampedProgress = progress.clamp(0.0, 1.0);
    final seconds = clampedProgress * referenceDurationSeconds;

    final scale = math.min(
      size.width / designWidth,
      size.height / designHeight,
    );
    final offsetY = (size.height - designHeight * scale) * 0.5;

    _paintBackground(canvas, size, scale);
    _paintCenterMonogramAndGlints(canvas, size, scale, offsetY, seconds);

    // Precompute exact world cuticle and tip points for each nail so the brush
    // sweeps 1:1 along every nail's exact world centreline on any screen size.
    final nailCuticles = <Offset>[];
    final nailTips = <Offset>[];
    final nailPolishProgress = <double>[];

    const brushStartSec = 0.52;
    const slotSec = 0.40; // 5 nails * 0.40s = 2.00s (0.52s to 2.52s)
    const glideSec = 0.13;
    const sweepSec = slotSec - glideSec; // 0.27s active stroke per nail

    for (var i = 0; i < _fingers.length; i++) {
      final spec = _fingers[i];
      final anchor = _fingerAnchor(spec, size, scale, offsetY);
      final cosA = math.cos(spec.angleRad);
      final sinA = math.sin(spec.angleRad);

      final cuticleDist = spec.cuticleX * scale;
      final tipDist = (spec.cuticleX + spec.nailLen) * scale;

      nailCuticles.add(
        Offset(anchor.dx + cosA * cuticleDist, anchor.dy + sinA * cuticleDist),
      );
      nailTips.add(
        Offset(anchor.dx + cosA * tipDist, anchor.dy + sinA * tipDist),
      );

      final sweepStart = brushStartSec + i * slotSec + glideSec;
      final sweepEnd = sweepStart + sweepSec;
      final rawSweep = intervalProgress(seconds, sweepStart, sweepEnd);
      final easedSweep = Curves.easeInOutCubic.transform(rawSweep);
      nailPolishProgress.add(easedSweep);
    }

    // Paint all five fingers and their sculpted almond nails.
    for (var i = 0; i < _fingers.length; i++) {
      final spec = _fingers[i];
      final slideStart = i * 0.055; // 55ms stagger
      final slideEnd = slideStart + 0.30; // Last finger finishes at 0.52s
      final slideRaw = intervalProgress(seconds, slideStart, slideEnd);
      final slideEase = Curves.easeOutCubic.transform(slideRaw);

      _paintFingerAndNail(
        canvas: canvas,
        size: size,
        scale: scale,
        offsetY: offsetY,
        spec: spec,
        slideEase: slideEase,
        polishProgress: nailPolishProgress[i],
      );
    }

    // Paint the animated nail polish brush between 0.52s and 2.86s.
    if (seconds >= brushStartSec && seconds <= 2.86) {
      _paintAnimatedBrush(
        canvas: canvas,
        size: size,
        scale: scale,
        seconds: seconds,
        cuticles: nailCuticles,
        tips: nailTips,
        brushStartSec: brushStartSec,
        slotSec: slotSec,
        glideSec: glideSec,
      );
    }
  }

  Offset _fingerAnchor(_FingerSpec spec, Size size, double scale, double offsetY) {
    final anchorX = spec.isRightEdge ? size.width : 0.0;
    final anchorY = offsetY + spec.edgeY * scale;
    return Offset(anchorX, anchorY);
  }

  void _paintBackground(Canvas canvas, Size size, double scale) {
    final fullRect = Offset.zero & size;

    final verticalPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          BrandConfig.bgCream,
          _bgMid,
          _bgBottom,
        ],
        stops: <double>[0.0, 0.52, 1.0],
      ).createShader(fullRect);
    canvas.drawRect(fullRect, verticalPaint);

    // Soft radial blush aura centred in the viewport.
    final center = Offset(size.width * 0.5, size.height * 0.47);
    final auraRadius = math.max(size.width, size.height) * 0.56;
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          BrandConfig.blushSoft.withValues(alpha: 0.92),
          BrandConfig.blushSoft.withValues(alpha: 0.42),
          BrandConfig.blushSoft.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: auraRadius));
    canvas.drawRect(fullRect, auraPaint);
  }

  void _paintFingerAndNail({
    required Canvas canvas,
    required Size size,
    required double scale,
    required double offsetY,
    required _FingerSpec spec,
    required double slideEase,
    required double polishProgress,
  }) {
    final anchor = _fingerAnchor(spec, size, scale, offsetY);
    final slideHiddenOffset = -(1.0 - slideEase) * 165.0;

    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.rotate(spec.angleRad);
    canvas.scale(scale, scale);
    canvas.translate(slideHiddenOffset, 0.0);

    final halfFinger = spec.fingerH * 0.5;
    final fingerBackX = -62.0;
    final fingerPadEndX = spec.cuticleX + spec.nailLen * 0.50;

    // Sculpted rounded finger silhouette extending seamlessly past the edge.
    final fingerPath = Path()
      ..moveTo(fingerBackX, -halfFinger)
      ..lineTo(fingerPadEndX - halfFinger * 0.85, -halfFinger)
      ..cubicTo(
        fingerPadEndX + 2.0,
        -halfFinger,
        fingerPadEndX + 6.0,
        -halfFinger * 0.55,
        fingerPadEndX + 6.0,
        0.0,
      )
      ..cubicTo(
        fingerPadEndX + 6.0,
        halfFinger * 0.55,
        fingerPadEndX + 2.0,
        halfFinger,
        fingerPadEndX - halfFinger * 0.85,
        halfFinger,
      )
      ..lineTo(fingerBackX, halfFinger)
      ..close();

    // Soft espresso drop shadow beneath the gripping finger.
    canvas.save();
    canvas.translate(0.0, 4.5);
    canvas.drawPath(
      fingerPath,
      Paint()
        ..color = BrandConfig.espresso.withValues(alpha: 0.11)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7.0),
    );
    canvas.restore();

    // Cylindrical warm skin tone shading.
    final fingerBounds = Rect.fromLTRB(
      fingerBackX,
      -halfFinger,
      fingerPadEndX + 6.0,
      halfFinger,
    );
    final skinPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFFEDD0BE),
          Color(0xFFE2BCA5),
          Color(0xFFD5A68C),
          Color(0xFFC28E74),
        ],
        stops: <double>[0.0, 0.32, 0.72, 1.0],
      ).createShader(fingerBounds);
    canvas.drawPath(fingerPath, skinPaint);

    // Subtle warm skin border hairline for crisp edge definition.
    canvas.drawPath(
      fingerPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = const Color(0xFFB58066).withValues(alpha: 0.35),
    );

    // Subtle knuckle crease arcs behind the cuticle.
    final creasePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFB37D63).withValues(alpha: 0.30);
    final creaseX = spec.cuticleX - 18.0;
    final creaseSpan = halfFinger * 0.44;
    canvas.drawPath(
      Path()
        ..moveTo(creaseX, -creaseSpan)
        ..quadraticBezierTo(creaseX + 3.2, 0.0, creaseX, creaseSpan),
      creasePaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(creaseX - 6.0, -creaseSpan * 0.78)
        ..quadraticBezierTo(
          creaseX - 3.5,
          0.0,
          creaseX - 6.0,
          creaseSpan * 0.78,
        ),
      creasePaint,
    );

    // Build the sculpted almond nail path in the same local space.
    final nailPath = _buildAlmondNailPath(
      cuticleX: spec.cuticleX,
      nailLen: spec.nailLen,
      nailH: spec.nailH,
    );
    final nailBounds = Rect.fromLTRB(
      spec.cuticleX - 6.0,
      -spec.nailH * 0.5,
      spec.cuticleX + spec.nailLen,
      spec.nailH * 0.5,
    );

    // Delicate cuticle pocket shadow around the nail base.
    canvas.save();
    canvas.translate(-1.2, 1.4);
    canvas.drawPath(
      nailPath,
      Paint()
        ..color = const Color(0xFF7D4B3A).withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );
    canvas.restore();

    // Bare blush nail bed base.
    final bareNailPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          Color(0xFFF6E3E6),
          Color(0xFFF0D2D8),
          Color(0xFFF9EFEF),
        ],
        stops: <double>[0.0, 0.58, 1.0],
      ).createShader(nailBounds);
    canvas.drawPath(nailPath, bareNailPaint);

    // Soft pale lunula crescent near the cuticle (visible when bare).
    canvas.save();
    canvas.clipPath(nailPath);
    final lunulaPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(spec.cuticleX + 2.0, 0.0),
        width: 16.0,
        height: spec.nailH * 0.62,
      ),
      lunulaPaint,
    );

    // Glossy polish reveal clipped inside the almond nail path.
    if (polishProgress > 0.0) {
      _paintPolishLayer(
        canvas: canvas,
        nailBounds: nailBounds,
        spec: spec,
        polishProgress: polishProgress,
      );
    }
    canvas.restore();

    // Refined nail rim outline.
    canvas.drawPath(
      nailPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = polishProgress > 0.15
            ? _darken(spec.polishColor, 0.18).withValues(alpha: 0.45)
            : const Color(0xFFD6B5BA).withValues(alpha: 0.72),
    );

    canvas.restore();
  }

  Path _buildAlmondNailPath({
    required double cuticleX,
    required double nailLen,
    required double nailH,
  }) {
    final nh = nailH * 0.5;
    final tipX = cuticleX + nailLen;

    return Path()
      ..moveTo(cuticleX + 4.0, -nh * 0.84)
      // Upper almond wall tapering smoothly to the sculpted tip.
      ..cubicTo(
        cuticleX + nailLen * 0.34,
        -nh * 1.04,
        cuticleX + nailLen * 0.74,
        -nh * 0.74,
        tipX,
        0.0,
      )
      // Lower almond wall returning to the lower cuticle corner.
      ..cubicTo(
        cuticleX + nailLen * 0.74,
        nh * 0.74,
        cuticleX + nailLen * 0.34,
        nh * 1.04,
        cuticleX + 4.0,
        nh * 0.84,
      )
      // Rounded U-shaped cuticle curve.
      ..cubicTo(
        cuticleX - 5.0,
        nh * 0.54,
        cuticleX - 5.0,
        -nh * 0.54,
        cuticleX + 4.0,
        -nh * 0.84,
      )
      ..close();
  }

  void _paintPolishLayer({
    required Canvas canvas,
    required Rect nailBounds,
    required _FingerSpec spec,
    required double polishProgress,
  }) {
    final revealFrontX = ui.lerpDouble(
      spec.cuticleX - 4.0,
      spec.cuticleX + spec.nailLen + 6.0,
      polishProgress,
    )!;
    final nh = spec.nailH * 0.5;

    // Rounded wet-polish leading edge right beneath the bristles.
    final revealPath = Path()
      ..moveTo(spec.cuticleX - 10.0, -nh - 6.0)
      ..lineTo(revealFrontX - 4.0, -nh - 6.0)
      ..quadraticBezierTo(
        revealFrontX + 5.5,
        0.0,
        revealFrontX - 4.0,
        nh + 6.0,
      )
      ..lineTo(spec.cuticleX - 10.0, nh + 6.0)
      ..close();

    canvas.save();
    canvas.clipPath(revealPath);

    final lightShade = _lighten(spec.polishColor, 0.16);
    final deepShade = _darken(spec.polishColor, 0.18);

    final polishPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          lightShade,
          spec.polishColor,
          deepShade,
        ],
        stops: const <double>[0.08, 0.52, 0.96],
      ).createShader(nailBounds);
    canvas.drawRect(nailBounds.inflate(4.0), polishPaint);

    // Subtle longitudinal gel depth sheen.
    final innerGlowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.15, -0.45),
        radius: 0.95,
        colors: <Color>[
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(nailBounds);
    canvas.drawRect(nailBounds, innerGlowPaint);

    // Crisp white specular top-coat shine streak sweeping behind the brush.
    final shineProgress = ((polishProgress - 0.12) / 0.88).clamp(0.0, 1.0);
    if (shineProgress > 0.0) {
      final streakStartX = spec.cuticleX + spec.nailLen * 0.14;
      final streakEndX = spec.cuticleX +
          spec.nailLen * (0.14 + 0.68 * Curves.easeOut.transform(shineProgress));
      final streakY = -nh * 0.36;

      final streakPath = Path()
        ..moveTo(streakStartX, streakY)
        ..quadraticBezierTo(
          (streakStartX + streakEndX) * 0.5,
          streakY - 2.4,
          streakEndX,
          streakY + 1.8,
        );

      canvas.drawPath(
        streakPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.62),
      );

      // Secondary crisp micro-highlight dot near the cuticle apex.
      canvas.drawCircle(
        Offset(spec.cuticleX + spec.nailLen * 0.12, -nh * 0.30),
        2.1 * shineProgress,
        Paint()..color = Colors.white.withValues(alpha: 0.78),
      );
    }

    canvas.restore();
  }

  void _paintAnimatedBrush({
    required Canvas canvas,
    required Size size,
    required double scale,
    required double seconds,
    required List<Offset> cuticles,
    required List<Offset> tips,
    required double brushStartSec,
    required double slotSec,
    required double glideSec,
  }) {
    final entryPoint = Offset(size.width + 88.0 * scale, -72.0 * scale);
    final exitPoint = Offset(size.width + 110.0 * scale, -88.0 * scale);

    late Offset tipWorld;
    late double brushAngleRad;
    late Color bristleColor;
    var opacity = 1.0;

    final sweepEndAll = brushStartSec + _fingers.length * slotSec; // 2.52s

    if (seconds < sweepEndAll) {
      final elapsed = seconds - brushStartSec;
      final index = (elapsed ~/ slotSec).clamp(0, _fingers.length - 1);
      final localSec = elapsed - index * slotSec;
      final spec = _fingers[index];
      bristleColor = spec.polishColor;

      final targetAngle = _brushAngleForFinger(spec);

      if (localSec < glideSec) {
        final u = Curves.easeInOutCubic.transform(
          (localSec / glideSec).clamp(0.0, 1.0),
        );
        final fromPoint = index == 0 ? entryPoint : tips[index - 1];
        final toPoint = cuticles[index];
        final fromAngle = index == 0
            ? -0.68
            : _brushAngleForFinger(_fingers[index - 1]);

        // Slight lift arc while gliding between nails.
        final liftArc = math.sin(u * math.pi) * (index == 0 ? 10.0 : 18.0) * scale;
        tipWorld = Offset(
          ui.lerpDouble(fromPoint.dx, toPoint.dx, u)!,
          ui.lerpDouble(fromPoint.dy, toPoint.dy, u)! - liftArc,
        );
        brushAngleRad = ui.lerpDouble(fromAngle, targetAngle, u)!;

        if (index == 0) {
          opacity = (u / 0.35).clamp(0.0, 1.0);
        }
      } else {
        final sweepU = Curves.easeInOutCubic.transform(
          ((localSec - glideSec) / (slotSec - glideSec)).clamp(0.0, 1.0),
        );
        tipWorld = Offset.lerp(cuticles[index], tips[index], sweepU)!;
        // Subtle wrist follow-through tilt along the stroke.
        brushAngleRad = targetAngle + (sweepU - 0.5) * 0.08;
      }
    } else {
      // 2.52s to 2.86s: Glide smoothly off the top-right edge.
      final exitU = Curves.easeInCubic.transform(
        intervalProgress(seconds, sweepEndAll, 2.86),
      );
      final lastSpec = _fingers.last;
      bristleColor = lastSpec.polishColor;
      tipWorld = Offset.lerp(tips.last, exitPoint, exitU)!;
      brushAngleRad = ui.lerpDouble(
        _brushAngleForFinger(lastSpec),
        -0.78,
        exitU,
      )!;
      opacity = (1.0 - ((exitU - 0.55) / 0.45).clamp(0.0, 1.0));
    }

    if (opacity <= 0.01) return;

    canvas.save();
    if (opacity < 0.999) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = Color.fromRGBO(255, 255, 255, opacity),
      );
    }

    // Bristle tip is anchored at exact local (0, 0).
    canvas.translate(tipWorld.dx, tipWorld.dy);
    canvas.rotate(brushAngleRad);
    canvas.scale(scale, scale);

    _drawBrushLocal(canvas, bristleColor);

    if (opacity < 0.999) {
      canvas.restore();
    }
    canvas.restore();
  }

  double _brushAngleForFinger(_FingerSpec spec) {
    // Keep the handle tilted naturally toward the upper-right of the screen
    // while tracking each finger's angle subtly.
    if (spec.isRightEdge) {
      return -0.52; // ~ -30 deg
    }
    return -0.66 + spec.angleRad * 0.35;
  }

  /// Draws the Warm Champagne and Deep Espresso nail polish brush in local
  /// coordinates with the bristle tip anchored at exact `(0, 0)`.
  void _drawBrushLocal(Canvas canvas, Color bristleColor) {
    // Soft shadow under the brush.
    final shadowPath = Path()
      ..moveTo(0.0, 2.0)
      ..lineTo(124.0, -5.0)
      ..lineTo(124.0, 13.0)
      ..close();
    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = BrandConfig.espresso.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5),
    );

    // 1. Bristles from exact (0, 0) to x = 26, tinted with the active polish.
    final bristlePath = Path()
      ..moveTo(0.0, 0.0)
      ..cubicTo(2.0, -5.8, 12.0, -6.2, 26.0, -4.4)
      ..lineTo(26.0, 4.4)
      ..cubicTo(12.0, 6.2, 2.0, 5.8, 0.0, 0.0)
      ..close();

    final bristleBounds = const Rect.fromLTRB(0.0, -6.5, 26.0, 6.5);
    canvas.drawPath(
      bristlePath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            _lighten(bristleColor, 0.14),
            bristleColor,
            _darken(bristleColor, 0.22),
          ],
        ).createShader(bristleBounds),
    );

    // Wet polish bead sheen near the bristle tip.
    canvas.drawPath(
      Path()
        ..moveTo(3.5, -2.0)
        ..quadraticBezierTo(11.0, -3.4, 21.0, -2.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.55),
    );

    // 2. Slim Deep Espresso stem (x = 26 to 52).
    final stemRect = const Rect.fromLTRB(25.5, -3.2, 52.0, 3.2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(stemRect, const Radius.circular(1.5)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF4A3A3D),
            BrandConfig.espresso,
            Color(0xFF1A1315),
          ],
        ).createShader(stemRect),
    );

    // 3. Warm Champagne metallic ferrule collar (x = 52 to 66).
    final ferruleRect = const Rect.fromLTRB(52.0, -5.6, 66.0, 5.6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(ferruleRect, const Radius.circular(2.2)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFE5C9B4),
            BrandConfig.champagne,
            Color(0xFF8C6952),
          ],
        ).createShader(ferruleRect),
    );

    // 4. Sculpted Deep Espresso luxury cap/handle (x = 65 to 126).
    final handlePath = Path()
      ..moveTo(65.0, -6.2)
      ..lineTo(118.0, -8.8)
      ..quadraticBezierTo(126.0, -8.8, 126.0, 0.0)
      ..quadraticBezierTo(126.0, 8.8, 118.0, 8.8)
      ..lineTo(65.0, 6.2)
      ..close();

    final handleBounds = const Rect.fromLTRB(65.0, -9.0, 126.0, 9.0);
    canvas.drawPath(
      handlePath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF47373A),
            BrandConfig.espresso,
            Color(0xFF1B1416),
          ],
        ).createShader(handleBounds),
    );

    // Subtle champagne reflection highlight along the handle ridge.
    canvas.drawLine(
      const Offset(70.0, -3.4),
      const Offset(116.0, -4.6),
      Paint()
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFE5C9B4).withValues(alpha: 0.42),
    );
  }

  void _paintCenterMonogramAndGlints(
    Canvas canvas,
    Size size,
    double scale,
    double offsetY,
    double seconds,
  ) {
    final revealRaw = intervalProgress(seconds, 2.62, 3.14);
    if (revealRaw <= 0.0) return;

    final ease = Curves.easeOutCubic.transform(revealRaw);
    final letterScale = ui.lerpDouble(0.82, 1.0, ease)!;

    // Position the statement G cleanly in the open pocket between the gripping
    // left fingers and the right thumb.
    final center = Offset(size.width * 0.52, offsetY + 306.0 * scale);

    final textPainter = TextPainter(
      text: TextSpan(
        text: monogram,
        style: TextStyle(
          fontFamily: 'Alex Brush',
          fontFamilyFallback: const <String>[
            BrandConfig.headingFontFamily,
            'Georgia',
            'serif',
          ],
          fontStyle: FontStyle.normal,
          fontSize: 175.0 * scale,
          fontWeight: FontWeight.w400,
          height: 1.0,
          color: BrandConfig.espresso.withValues(alpha: ease),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(letterScale, letterScale);
    textPainter.paint(
      canvas,
      Offset(-textPainter.width * 0.5, -textPainter.height * 0.5),
    );
    canvas.restore();

    // Two subtle 4-point Champagne and Dusty Rose glints flanking the monogram.
    final glintRaw = intervalProgress(seconds, 2.74, 3.24);
    if (glintRaw > 0.0) {
      final glintEase = Curves.easeOutBack.transform(glintRaw);
      final glintAlpha = glintRaw.clamp(0.0, 1.0);

      _drawFourPointGlint(
        canvas: canvas,
        center: Offset(center.dx + 44.0 * scale, center.dy - 44.0 * scale),
        radius: 11.0 * scale * glintEase,
        color: BrandConfig.champagne.withValues(alpha: 0.88 * glintAlpha),
      );
      _drawFourPointGlint(
        canvas: canvas,
        center: Offset(center.dx - 42.0 * scale, center.dy + 34.0 * scale),
        radius: 7.5 * scale * glintEase,
        color: BrandConfig.rosePrimary.withValues(alpha: 0.82 * glintAlpha),
      );
    }
  }

  void _drawFourPointGlint({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required Color color,
  }) {
    if (radius <= 0.2) return;
    final inner = radius * 0.22;
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + inner * 0.4,
        center.dy - inner * 0.4,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + inner * 0.4,
        center.dy + inner * 0.4,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - inner * 0.4,
        center.dy + inner * 0.4,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - inner * 0.4,
        center.dy - inner * 0.4,
        center.dx,
        center.dy - radius,
      )
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  static Color _lighten(Color color, double amount) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  static Color _darken(Color color, double amount) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }

  @override
  bool shouldRepaint(covariant GlossitSplashPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.monogram != monogram;
  }
}
