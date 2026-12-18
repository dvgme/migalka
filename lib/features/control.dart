part of '../app/app.dart';

extension Controls on View {
  Widget dot(int n, VoidCallback action) => IconButton(
    padding: EdgeInsets.zero,
    onPressed: action,
    icon: CircleAvatar(
      radius: 15,
      backgroundColor: color(n),
      child: a.value == n
          ? Icon(
              Icons.check,
              size: 17,
              color: color(n).computeLuminance() > .4
                  ? Colors.black
                  : Colors.white,
            )
          : null,
    ),
  );
  List<Widget> control() {
    final hsv = HSVColor.fromColor(color(a.value)),
        code = a.value.toRadixString(16).padLeft(6, '0').toUpperCase();
    final size = min(286.0, MediaQuery.sizeOf(c).width - 60), r = size / 2;
    void pick(Offset pos) {
      final d = pos - Offset(r, r);
      s.change(
        value: rgb(
          HSVColor.fromAHSV(
            1,
            d.direction * 180 / pi % 360,
            min(1, d.distance / r),
            1,
          ).toColor(),
        ),
      );
    }

    final point = Offset.fromDirection(hsv.hue * pi / 180, hsv.saturation * r);
    final values = channels(a.value, 'RGB', 100);
    return [
      Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: GestureDetector(
            onTapUp: (d) => pick(d.localPosition),
            onPanStart: (d) => pick(d.localPosition),
            onPanUpdate: (d) => pick(d.localPosition),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        width: 1,
                        color: Theme.of(c).colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                ),
                RepaintBoundary(
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: [
                          for (int i = 0; i <= 6; i++)
                            HSVColor.fromAHSV(1, i * 60, 1, 1).toColor(),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: color(a.value).withValues(alpha: .28),
                          blurRadius: 50,
                        ),
                      ],
                    ),
                    foregroundDecoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Colors.white, Color(0x00ffffff)],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: r + point.dx - 14,
                  top: r + point.dy - 14,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color(a.value),
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [BoxShadow(blurRadius: 5)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(radius: 12, backgroundColor: color(a.value)),
          TextButton(
            onPressed: () async {
              final v = await ask(
                'HEX',
                code,
                valid: (v) => RegExp(r'^#?[a-fA-F0-9]{6}$').hasMatch(v),
              );
              if (v != null) {
                s.change(value: int.parse(v.replaceAll('#', ''), radix: 16));
              }
            },
            child: Text(
              '#$code',
              style: const TextStyle(fontSize: 19, letterSpacing: 2),
            ),
          ),
          IconButton(
            tooltip: l.favorite,
            onPressed: () {
              s.tap();
              s.scenes.add(
                Scene('#$code', a.value, level: a.level, star: true),
              );
              s.changed();
              ScaffoldMessenger.of(c)
                  .showSnackBar(SnackBar(content: Text(l.saved)));
            },
            icon: const Icon(Icons.favorite_border),
          ),
        ],
      ),
      brightness(),
      Row(
        children: [
          for (final n in [
            0xff0000,
            0xff9200,
            0xffff00,
            0x00ff00,
            0x00ffff,
            0x0000ff,
            0xbf38ff,
            0xff2050,
          ])
            Expanded(child: dot(n, () => s.change(value: n))),
        ],
      ),
      for (int i = 0; i < 3; i++)
        InkWell(
          onTap: () async {
            final v = await ask(
              'RGB'[i],
              '${values[i]}',
              valid: (x) =>
                  RegExp(r'^[0-9]{1,3}$').hasMatch(x) && int.parse(x) <= 255,
            );
            if (v != null) {
              s.change(value: withChannel(a.value, i, int.parse(v)));
            }
          },
          child: slider(
            'RGB'[i],
            values[i],
            (v) => s.change(value: withChannel(a.value, i, v)),
            max: 255,
            tint: const [
              Color(0xffff5774),
              Color(0xff34c988),
              Color(0xff538bff),
            ][i],
          ),
        ),
      heading(l.white),
      Wrap(
        children: [
          for (final n in [
            0xffaf63,
            0xffd69f,
            0xffefda,
            0xffffff,
            0xdbecff,
            0xb1ceff,
          ])
            dot(n, () => s.change(value: n)),
        ],
      ),
    ];
  }
}
