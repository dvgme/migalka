part of '../app/app.dart';

class _RemotePanel extends StatelessWidget {
  const _RemotePanel({required this.child, this.tint, this.device = false});

  final Widget child;
  final Color? tint;
  final bool device;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final surface = dark
        ? device
              ? const Color(0xff151415)
              : const Color(0xff111011)
        : scheme.surfaceContainerLow;
    return Material(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(device ? 13 : 15),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: tint == null
          ? child
          : DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -.5),
                  radius: .72,
                  colors: [
                    Color.alphaBlend(tint!.withValues(alpha: .15), surface),
                    surface,
                  ],
                ),
              ),
              child: child,
            ),
    );
  }
}

class _RemoteTag extends StatelessWidget {
  const _RemoteTag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 9,
            height: 1.1,
            fontWeight: FontWeight.w800,
            letterSpacing: .75,
          ),
        ),
      ),
    );
  }
}

class _RemoteButton extends StatelessWidget {
  const _RemoteButton({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(7),
      side: BorderSide(color: scheme.outlineVariant),
    );
    return Material(
      color: scheme.surfaceContainerLow,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          alignment: AlignmentDirectional.centerStart,
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: child,
        ),
      ),
    );
  }
}

class _RemoteDot extends StatelessWidget {
  const _RemoteDot(this.color, {required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    child: SizedBox.square(dimension: size),
  );
}

class _RemoteSwatch extends StatelessWidget {
  const _RemoteSwatch({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: Tooltip(
      message: label,
      child: InkResponse(
        onTap: onTap,
        radius: 21,
        child: SizedBox(
          height: 42,
          child: Center(
            child: Container(
              width: 26,
              height: 26,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? Theme.of(context).colorScheme.onSurface
                      : Colors.transparent,
                ),
              ),
              child: _RemoteDot(color(value), size: 18),
            ),
          ),
        ),
      ),
    ),
  );
}

class _RemotePower extends StatelessWidget {
  const _RemotePower({
    required this.active,
    required this.caption,
    required this.label,
    required this.onTap,
  });

  final bool active;
  final String caption;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = active ? scheme.surface : scheme.onSurfaceVariant;
    final content = Text(
      caption,
      style: TextStyle(
        color: foreground,
        fontSize: 9,
        letterSpacing: .4,
        fontWeight: FontWeight.w800,
      ),
    );
    final knob = _RemoteDot(foreground, size: 22);
    return Semantics(
      container: true,
      button: true,
      toggled: active,
      label: label,
      enabled: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(26),
          child: SizedBox(
            height: 46,
            child: Center(
              child: Opacity(
                opacity: onTap == null ? .68 : 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    color: active ? scheme.onSurface : scheme.surfaceContainer,
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!active) ...[knob, const SizedBox(width: 4)],
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: content,
                        ),
                        if (active) ...[const SizedBox(width: 4), knob],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RemoteTab extends StatelessWidget {
  const _RemoteTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = selected ? scheme.onSurface : scheme.onSurfaceVariant;
    return Semantics(
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              if (selected) Container(width: 15, height: 1, color: ink),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 19, color: ink),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ink,
                          fontSize: 10,
                          height: 1.1,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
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
    );
  }
}

class _RemoteBrightness extends StatelessWidget {
  const _RemoteBrightness({
    required this.name,
    required this.value,
    required this.onChanged,
  });

  final String name;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return _RemotePanel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 8, 11, 10),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _RemoteTag(name),
                  ),
                ),
                Icon(
                  Icons.wb_sunny_outlined,
                  color: scheme.onSurfaceVariant,
                  size: 18,
                ),
              ],
            ),
            ExcludeSemantics(
              child: Text.rich(
                TextSpan(
                  text: '$value',
                  children: [
                    TextSpan(
                      text: '%',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 22,
                        letterSpacing: -.7,
                      ),
                    ),
                  ],
                ),
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 38,
                  height: 1.08,
                  letterSpacing: -2,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            SizedBox(
              height: 36,
              child: Semantics(
                label: name,
                child: SliderTheme(
                  data: theme.sliderTheme.copyWith(
                    activeTrackColor: scheme.onSurface,
                    inactiveTrackColor: scheme.outlineVariant,
                    trackHeight: 4,
                    thumbShape: const _DialThumb(),
                    trackShape: const RoundedRectSliderTrackShape(),
                  ),
                  child: Slider(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    value: value.toDouble(),
                    max: 100,
                    semanticFormatterCallback: (v) => '${v.round()}%',
                    onChanged: (v) => onChanged(v.round()),
                  ),
                ),
              ),
            ),
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final tick in [0, 25, 50, 75, 100])
                    SizedBox(
                      width: max(
                        24,
                        MediaQuery.textScalerOf(context).scale(21),
                      ),
                      child: Column(
                        children: [
                          Container(width: 1, height: 4, color: scheme.outline),
                          const SizedBox(height: 3),
                          Text(
                            '$tick',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 9,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DialThumb extends SliderComponentShape {
  const _DialThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(24, 17);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final thumb = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 24, height: 17),
      const Radius.circular(7),
    );
    canvas.drawRRect(thumb, Paint()..color = const Color(0xfff6f1ed));
    final grip = Paint()
      ..color = const Color(0xff827771)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1;
    for (final x in [-4.0, 0.0, 4.0]) {
      canvas.drawLine(center + Offset(x, -3), center + Offset(x, 3), grip);
    }
  }
}

class _ColorSector extends StatelessWidget {
  const _ColorSector({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final int value;
  final String label;
  final ValueChanged<int> onChanged;

  static const width = 328.0;
  static const height = 210.0;
  static const center = Offset(164, 154);
  static const inner = 45.0;
  static const outer = 136.0;
  static const start = -200.0;
  static const sweep = 220.0;
  static const firstHue = 226.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hsv = HSVColor.fromColor(color(value));

    int at(double hue, double saturation) =>
        rgb(HSVColor.fromAHSV(1, hue % 360, saturation, 1).toColor());

    void select(int next) {
      if (value != next) onChanged(next);
    }

    final accessibleSaturation = max(hsv.saturation, .15);
    final previous = at(hsv.hue - 6, accessibleSaturation);
    final next = at(hsv.hue + 6, accessibleSaturation);
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = min(width, constraints.maxWidth);
        final scale = side / width;
        void pick(Offset position) {
          final delta = position / scale - center;
          var degrees = delta.direction * 180 / pi;
          if (degrees >= 90) degrees -= 360;
          final turn = ((degrees - start) / sweep).clamp(0, .999);
          final saturation = ((delta.distance - inner) / (outer - inner))
              .clamp(0, 1)
              .toDouble();
          select(at(firstHue + 360 * turn, saturation));
        }

        return Center(
          child: Semantics(
            label: label,
            value: '#${_hexColor(value)}',
            increasedValue: '#${_hexColor(next)}',
            decreasedValue: '#${_hexColor(previous)}',
            onIncrease: () => select(next),
            onDecrease: () => select(previous),
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                    select(next),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                    select(next),
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                    select(previous),
                const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                    select(previous),
              },
              child: Focus(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) => pick(details.localPosition),
                  onPanStart: (details) => pick(details.localPosition),
                  onPanUpdate: (details) => pick(details.localPosition),
                  child: SizedBox(
                    width: side,
                    height: height * scale,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        RepaintBoundary(
                          child: CustomPaint(
                            isComplex: true,
                            painter: _SectorTicks(scheme.outline),
                          ),
                        ),
                        CustomPaint(painter: _SectorHandle(hsv)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectorTicks extends CustomPainter {
  const _SectorTicks(this.tickColor);

  final Color tickColor;

  @override
  void paint(Canvas canvas, Size size) {
    const sectors = 36;
    const rings = 7;
    const step = _ColorSector.sweep / sectors;
    const band = (_ColorSector.outer - _ColorSector.inner) / rings;
    final scale = size.width / _ColorSector.width;
    canvas.scale(scale);
    canvas.translate(_ColorSector.center.dx, _ColorSector.center.dy);
    final dashedRim = Rect.fromCircle(
      center: Offset.zero,
      radius: _ColorSector.outer + 7,
    );
    final tick = Paint()
      ..color = tickColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = .75;
    for (int i = 0; i < 110; i++) {
      final angle = (_ColorSector.start + i * 2) * pi / 180;
      canvas.drawArc(dashedRim, angle, pi / 180, false, tick);
    }
    for (int i = 0; i <= 12; i++) {
      final angle =
          (_ColorSector.start + i * _ColorSector.sweep / 12) * pi / 180;
      canvas.drawLine(
        Offset.fromDirection(angle, _ColorSector.outer + 7),
        Offset.fromDirection(angle, _ColorSector.outer + (i % 3 == 0 ? 13 : 9)),
        tick,
      );
    }
    final fill = Paint();
    for (int ring = 0; ring < rings; ring++) {
      final inner = _ColorSector.inner + ring * band;
      final outerArc = Rect.fromCircle(
        center: Offset.zero,
        radius: inner + band + .23,
      );
      final innerArc = Rect.fromCircle(center: Offset.zero, radius: inner);

      for (int sector = 0; sector < sectors; sector++) {
        final start = (_ColorSector.start + sector * step) * pi / 180;
        const span = (step + .16) * pi / 180;
        final arc = Path()
          ..arcTo(outerArc, start, span, true)
          ..arcTo(innerArc, start + span, -span, false)
          ..close();
        fill.color = HSVColor.fromAHSV(
          1,
          (_ColorSector.firstHue + (sector + .5) * 10) % 360,
          ring / (rings - 1),
          .98,
        ).toColor();
        canvas.drawPath(arc, fill);
      }
    }
  }

  @override
  bool shouldRepaint(_SectorTicks oldDelegate) =>
      oldDelegate.tickColor != tickColor;
}

class _SectorHandle extends CustomPainter {
  const _SectorHandle(this.selected);

  final HSVColor selected;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _ColorSector.width);
    final angle =
        (_ColorSector.start +
            ((selected.hue - _ColorSector.firstHue) % 360) /
                360 *
                _ColorSector.sweep) *
        pi /
        180;
    final distance =
        _ColorSector.inner +
        5 +
        selected.saturation * (_ColorSector.outer - _ColorSector.inner - 10);
    final point = _ColorSector.center + Offset.fromDirection(angle, distance);
    canvas.drawCircle(point, 10, Paint()..color = const Color(0xff140e0b));
    canvas.drawCircle(point, 8.6, Paint()..color = const Color(0xfffff8f2));
    canvas.drawCircle(point, 6.5, Paint()..color = selected.toColor());
  }

  @override
  bool shouldRepaint(_SectorHandle oldDelegate) =>
      oldDelegate.selected != selected;
}

class _ExactColorDialog extends StatefulWidget {
  const _ExactColorDialog({
    required this.value,
    required this.l,
    required this.hexFirst,
  });

  final int value;
  final AppLocalizations l;
  final bool hexFirst;

  @override
  State<_ExactColorDialog> createState() => _ExactColorDialogState();
}

class _ExactColorDialogState extends State<_ExactColorDialog> {
  final form = GlobalKey<FormState>();
  late final hex = TextEditingController(text: _hexColor(widget.value));
  late final rgbFields = [
    for (final value in channels(widget.value, 'RGB', 100))
      TextEditingController(text: '$value'),
  ];

  int? _parseHex(String text) => RegExp(r'^#?[a-fA-F0-9]{6}$').hasMatch(text)
      ? int.parse(text.replaceFirst('#', ''), radix: 16)
      : null;

  int? _parseChannel(String? text) {
    final value = int.tryParse(text ?? '');
    return value != null && value >= 0 && value <= 255 ? value : null;
  }

  @override
  void dispose() {
    hex.dispose();
    for (final field in rgbFields) {
      field.dispose();
    }
    super.dispose();
  }

  void _syncChannels(String text) {
    final value = _parseHex(text);
    if (value == null) return;
    final values = channels(value, 'RGB', 100);
    for (int i = 0; i < values.length; i++) {
      rgbFields[i].text = '${values[i]}';
    }
  }

  void _syncHex(String _) {
    final values = rgbFields.map((field) => _parseChannel(field.text)).toList();
    if (values.every((value) => value != null)) {
      hex.text = _hexColor((values[0]! << 16) | (values[1]! << 8) | values[2]!);
    }
  }

  void _submit() {
    if (form.currentState!.validate()) {
      Navigator.of(context).pop(_parseHex(hex.text));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.l.exactColor),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        children: [
          TextFormField(
            controller: hex,
            autofocus: widget.hexFirst,
            decoration: const InputDecoration(labelText: 'HEX'),
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            validator: (text) =>
                _parseHex(text ?? '') == null ? widget.l.invalid : null,
            onChanged: _syncChannels,
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < rgbFields.length; i++) ...[
                if (i != 0) const SizedBox(width: 7),
                Expanded(
                  child: TextFormField(
                    controller: rgbFields[i],
                    autofocus: i == 0 && !widget.hexFirst,
                    decoration: InputDecoration(
                      labelText: 'RGB'[i],
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    validator: (text) =>
                        _parseChannel(text) == null ? '0–255' : null,
                    onChanged: _syncHex,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(widget.l.cancel),
      ),
      FilledButton(onPressed: _submit, child: Text(widget.l.ok)),
    ],
  );
}
