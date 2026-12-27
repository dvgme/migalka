part of 'app.dart';

ThemeData _studioTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xffb94a24),
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xffffb783) : const Color(0xff8e3518),
        onPrimary: dark ? const Color(0xff26130c) : Colors.white,
        primaryContainer: dark
            ? const Color(0xff39261f)
            : const Color(0xffffe0ce),
        onPrimaryContainer: dark
            ? const Color(0xffffd6bd)
            : const Color(0xff4a1b0b),
        surface: dark ? const Color(0xff101011) : const Color(0xfffaf7f4),
        surfaceContainerLow: dark ? const Color(0xff171718) : Colors.white,
        surfaceContainer: dark
            ? const Color(0xff1d1c1e)
            : const Color(0xfff0ebe6),
        surfaceContainerHigh: dark
            ? const Color(0xff252426)
            : const Color(0xffeae3de),
        surfaceContainerHighest: dark
            ? const Color(0xff2e2c2d)
            : const Color(0xffe2d9d3),
        onSurface: dark ? const Color(0xfffaf7f4) : const Color(0xff211d1a),
        onSurfaceVariant: dark
            ? const Color(0xffb5ada9)
            : const Color(0xff655852),
        outline: dark ? const Color(0xff8f837d) : const Color(0xff82736b),
        outlineVariant: dark
            ? const Color(0xff373335)
            : const Color(0xffdfd5ce),
      );
  final base = ThemeData(colorScheme: scheme);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    textTheme: base.textTheme.copyWith(
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontSize: 24,
        height: 1.15,
        fontWeight: FontWeight.w700,
        letterSpacing: -.65,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 17,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -.25,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? scheme.onSurface
              : scheme.onSurfaceVariant,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 23,
          color: states.contains(WidgetState.selected)
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainer,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      side: BorderSide(color: scheme.outlineVariant),
      backgroundColor: scheme.surfaceContainer,
      selectedColor: scheme.primaryContainer,
    ),
    sliderTheme: base.sliderTheme.copyWith(
      trackHeight: 5,
      inactiveTrackColor: scheme.surfaceContainerHighest,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: shape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: shape,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 12),
    ),
  );
}

AppBar _studioBar(
  BuildContext context, {
  required Widget title,
  Widget? leading,
  List<Widget>? actions,
}) => AppBar(
  leading: leading,
  actions: actions,
  title: title,
  titleTextStyle: Theme.of(context).textTheme.headlineSmall
      ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
  centerTitle: false,
  toolbarHeight: max(66, 26 + MediaQuery.textScalerOf(context).scale(24)),
);

class _MigalkaMark extends StatelessWidget {
  const _MigalkaMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .25),
    child: Image.asset(
      'assets/art/migalka-mark.png',
      width: size,
      height: size,
      excludeFromSemantics: true,
    ),
  );
}

class _Surface extends StatelessWidget {
  const _Surface({required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile(this.icon, {this.active = false});

  final IconData icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: active ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(11),
      ),
      child: SizedBox.square(
        dimension: 38,
        child: Icon(
          icon,
          size: 20,
          color: active ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _AmberGlass extends StatelessWidget {
  const _AmberGlass();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        'assets/art/amber-glass.jpg',
        alignment: Alignment.centerRight,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xe4151212), Color(0x89151212), Color(0x22151212)],
            stops: [0, .56, 1],
          ),
        ),
      ),
    ],
  );
}

class _SceneCover extends StatelessWidget {
  const _SceneCover(this.scene, {this.index, required this.child});

  final Scene scene;
  final int? index;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: index == null ? 10 : 0),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: CustomPaint(
        painter: _SceneLight(color(scene.value), index ?? scene.mode.index),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    ),
  );
}

class _SceneLight extends CustomPainter {
  const _SceneLight(this.tint, this.variant);

  final Color tint;
  final int variant;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..color = const Color(0xff151315));
    canvas.save();
    canvas.translate(size.width * .78, size.height * .25);
    canvas.rotate((variant.isEven ? -1 : 1) * (.44 + (variant % 4) * .17));
    final shape = Rect.fromCenter(
      center: Offset.zero,
      width: size.width * 1.5,
      height: size.height * 1.5,
    );
    final light = Paint()
      ..shader = RadialGradient(
        colors: [
          tint.withValues(alpha: .75),
          tint.withValues(alpha: .23),
          tint.withValues(alpha: 0),
        ],
        stops: const [0, .48, 1],
      ).createShader(shape);
    canvas.drawOval(shape, light);
    for (int i = 0; i < 4; i++) {
      final beam = shape.deflate((i + 1) * size.shortestSide * .078);
      if (beam.isEmpty) continue;
      canvas.drawOval(
        beam,
        Paint()
          ..color = tint.withValues(alpha: .14 + i * .06)
          ..strokeWidth = 1.1
          ..style = PaintingStyle.stroke,
      );
    }
    canvas.restore();
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00100e10), Color(0xdc100e10)],
          stops: [0, .94],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_SceneLight oldDelegate) =>
      oldDelegate.tint != tint || oldDelegate.variant != variant;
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
          const Color(0xffd3504f),
          const Color(0xffffc274),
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
        paint.color = Color.lerp(paint.color, const Color(0xff321e1a), .35)!;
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
