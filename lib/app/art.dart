part of 'app.dart';

// Both sheets share a 2 × 4 grid. Clip inside each seam before scaling.
class _Artwork extends StatelessWidget {
  const _Artwork(
    this.index, {
    this.scene = false,
    this.light = false,
    this.tint,
  });
  final int index;
  final bool scene, light;
  final Color? tint;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.cover,
    alignment: scene ? const Alignment(.45, 0) : Alignment.centerRight,
    clipBehavior: Clip.hardEdge,
    child: SizedBox(
      width: 879,
      height: 212,
      child: Stack(
        children: [
          Positioned(
            left: -4.0 - 887 * (index % 2),
            top: -4.0 - 221.75 * (index ~/ 2),
            width: 1774,
            height: 887,
            child: Image.asset(
              'assets/art/${scene
                  ? "scenes"
                  : light
                  ? "light"
                  : "headers"}.png',
              excludeFromSemantics: true,
              color: tint,
              colorBlendMode: BlendMode.modulate,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ],
      ),
    ),
  );
}

AppBar _artBar(
  BuildContext context,
  int index, {
  required Widget title,
  Widget? leading,
  List<Widget>? actions,
}) {
  final light = Theme.of(context).brightness == Brightness.light;
  return AppBar(
    leading: leading,
    actions: actions,
    title: title,
    centerTitle: false,
    toolbarHeight: 72,
    foregroundColor: light ? const Color(0xff191935) : Colors.white,
    backgroundColor: light ? Colors.white : const Color(0xff05071c),
    systemOverlayStyle: light
        ? SystemUiOverlayStyle.dark
        : SystemUiOverlayStyle.light,
    flexibleSpace: SafeArea(
      bottom: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _Artwork(index, light: light),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: light
                    ? const [
                        Colors.white,
                        Color(0xd0ffffff),
                        Color(0x10ffffff),
                        Color(0xbcffffff),
                      ]
                    : const [
                        Color(0xe005071c),
                        Color(0xb005071c),
                        Color(0x1005071c),
                        Color(0x9505071c),
                      ],
                stops: [0, .43, .76, 1],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SceneCover extends StatelessWidget {
  const _SceneCover(this.scene, {this.index, required this.child});
  final Scene scene;
  final int? index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: index == null ? 10 : 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xff0a1024),
                child: index != null
                    ? _Artwork(index!, scene: true)
                    : _Artwork(
                        scene.hardware != null
                            ? 7
                            : scene.mode == Mode.solid
                            ? 0
                            : 1,
                        tint: Color.lerp(color(scene.value), Colors.white, .2),
                      ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: index != null
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x00040a18),
                            Color(0x25040a18),
                            Color(0xf5040a18),
                          ],
                          stops: [0, .38, 1],
                        )
                      : const LinearGradient(
                          colors: [
                            Color(0xfa05091c),
                            Color(0x7105091c),
                            Color(0xb505091c),
                          ],
                        ),
                ),
              ),
            ),
            Material(type: MaterialType.transparency, child: child),
          ],
        ),
      ),
    );
  }
}

// Static signal samples keep even the blink preview safe to browse.
class _Signal extends CustomPainter {
  const _Signal(this.mode, this.base, this.light);
  final Mode mode;
  final Color base;
  final bool light;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.5;
    for (int i = 0; i < 17; i++) {
      final t = i / 16;
      final height = switch (mode) {
        Mode.solid => .45,
        Mode.fade => .15 + .8 * t,
        Mode.rainbow => .5 + .32 * sin(t * 2 * pi),
        Mode.breathe => .13 + .85 * pow(sin(t * pi), 2),
        Mode.pulse =>
          i == 8
              ? 1.0
              : i == 7 || i == 9
              ? 0.52
              : .1,
        Mode.steps => .12 + .22 * (i ~/ 4),
        Mode.blink => i % 6 < 3 ? 0.78 : .06,
        Mode.random => .12 + .86 * ((i * 13) % 17) / 17,
        Mode.custom => .45 + .32 * cos(t * pi * 4),
      };
      paint.color = switch (mode) {
        Mode.solid ||
        Mode.breathe ||
        Mode.pulse ||
        Mode.blink => Color.lerp(base, Colors.white, .24)!,
        Mode.fade => Color.lerp(
          const Color(0xff5440bd),
          const Color(0xff73ffff),
          t,
        )!,
        _ => HSVColor.fromAHSV(
          1,
          (185 + 245 * (mode == Mode.random ? (i * 7 % 17) / 17 : t)) % 360,
          .78,
          1,
        ).toColor(),
      };
      if (light) {
        paint.color = Color.lerp(paint.color, const Color(0xff231b54), .35)!;
      }
      final x = 3 + (size.width - 6) * t;
      canvas.drawLine(
        Offset(x, size.height * (1 - height) / 2),
        Offset(x, size.height * (1 + height) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Signal old) =>
      old.mode != mode || old.base != base || old.light != light;
}
