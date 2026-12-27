part of '../app/app.dart';

extension Hardware on View {
  Future<void> play(Scene preset) async {
    if (!s.supportsModes) {
      ScaffoldMessenger.of(c).showSnackBar(
        SnackBar(content: Text(s.mixed ? l.mixedHint : l.connectStrip)),
      );
      return;
    }
    if (!s.canPlayStripMode(preset)) {
      ScaffoldMessenger.of(c)
          .showSnackBar(SnackBar(content: Text(l.wrongStrip)));
      return;
    }
    s.tap();
    s.change(preset: preset);
  }
}

class HardwarePanel extends ConsumerStatefulWidget {
  const HardwarePanel({super.key});
  @override
  ConsumerState<HardwarePanel> createState() => _HardwarePanelState();
}

class _HardwarePanelState extends ConsumerState<HardwarePanel>
    with SingleTickerProviderStateMixin {
  late final animation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();
  final scroll = ScrollController();
  int group = -1;
  int? pendingSpeed, pendingLevel, focusId;
  bool? reversed;
  String query = '';
  bool starred = false;
  @override
  void dispose() {
    scroll.dispose();
    animation.dispose();
    super.dispose();
  }

  void filter(VoidCallback fn) {
    setState(fn);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(store), l = AppLocalizations.of(context)!;
    final view = View(context, s, l), a = s.scene;
    final groups = l.groups.split(','),
        directions = l.directions.split(','),
        colors = l.colors.split(',');
    String name(StripEffect e) =>
        '#${e.id}  ${groups[e.group]}${e.direction == 0 ? '' : ' · ${directions[e.direction]}'}';
    String palette(StripEffect e) => e.id == 255 || e.id <= 2
        ? ''
        : e.palette
              .split('')
              .map((x) => colors['rgbycvwk76_?'.indexOf(x)])
              .join(' · ');
    final modes = s.stripModes;
    int favoriteId(StripEffect e) => e.id + (s.melk ? 1000 : 0);
    final rows = modes
        .where(
          (e) =>
              (group < 0 || group == e.group) &&
              (!starred || s.favorites.contains(favoriteId(e))) &&
              ('${name(e)} ${palette(e)}'.toLowerCase().contains(query)),
        )
        .toList();
    final active = s.activeStripMode;
    final enabled = s.supportsModes;
    final speed = pendingSpeed ?? a.speed, level = pendingLevel ?? a.level;
    final canReverse = !s.melk && !s.mixedModeCatalogs;
    final reverse = canReverse ? reversed ?? a.reverse : null;
    final focus = modes.firstWhere(
      (e) => e.id == (focusId ?? active),
      orElse: () => rows.firstOrNull ?? modes.first,
    );
    void choose(StripEffect e) {
      setState(() => focusId = e.id);
      FocusScope.of(context).unfocus();
      view.play(
        Scene.from(a.toJson())
          ..speed = speed
          ..level = level
          ..reverse = reverse
          ..mode = Mode.solid
          ..melk = s.melk
          ..hardware = e.id,
      );
    }

    void step(int delta) {
      final i = rows.indexWhere((e) => e.id == (focusId ?? active));
      final j = i < 0
          ? (delta > 0 ? 0 : rows.length - 1)
          : (i + delta) % rows.length;
      scroll.animateTo(
        min(scroll.position.maxScrollExtent, j * 80.0),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
      if (enabled) {
        choose(rows[j]);
      } else {
        setState(() => focusId = rows[j].id);
      }
    }

    final compact =
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        MediaQuery.sizeOf(context).height < 520;
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: _studioBar(
          context,
          leading: const CloseButton(),
          title: Text(l.stripModes),
          actions: [
            IconButton(
              tooltip: l.favorites,
              onPressed: () => filter(() => starred = !starred),
              icon: Icon(starred ? Icons.favorite : Icons.favorite_border),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  onChanged: (q) =>
                      filter(() => query = q.trim().toLowerCase()),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search),
                    hintText: l.findMode,
                  ),
                ),
              ),
              SizedBox(
                height: 52,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  scrollDirection: Axis.horizontal,
                  itemCount: groups.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, i) => ChoiceChip(
                    label: Text(i == 0 ? l.allModes : groups[i - 1]),
                    selected: group == i - 1,
                    onSelected: (_) => filter(() => group = i - 1),
                  ),
                ),
              ),
              if (!compact)
                Text(
                  enabled ? l.hardwareNote : l.connectStrip,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (!compact && enabled && s.mixedModeCatalogs)
                Text(
                  l.commonStripModes,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              Expanded(
                child: rows.isEmpty
                    ? Center(child: Text(l.noMatches))
                    : ListView.builder(
                        controller: scroll,
                        itemExtent: 80,
                        itemCount: rows.length,
                        itemBuilder: (_, i) {
                          final e = rows[i];
                          return ListTile(
                            selected: focus.id == e.id,
                            selectedTileColor: Theme.of(context)
                                .colorScheme
                                .primaryContainer
                                .withValues(alpha: .38),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                            ),
                            title: Text(
                              "#${e.id}   ${groups[e.group]}",
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              [
                                if (e.direction != 0) directions[e.direction],
                                if (palette(e).isNotEmpty) palette(e),
                              ].join(" · "),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            leading: IconButton(
                              tooltip: l.sketch,
                              padding: EdgeInsets.zero,
                              onPressed: () => setState(() => focusId = e.id),
                              icon: SizedBox(
                                width: 48,
                                height: 28,
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: StripPreview(
                                      e,
                                      animation,
                                      MediaQuery.disableAnimationsOf(context),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: l.favorite,
                              onPressed: () {
                                if (!s.favorites.add(favoriteId(e))) {
                                  s.favorites.remove(favoriteId(e));
                                }
                                s.changed();
                              },
                              icon: Icon(
                                s.favorites.contains(favoriteId(e))
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                              ),
                            ),
                            onTap: () {
                              if (enabled) {
                                choose(e);
                              } else {
                                setState(() => focusId = e.id);
                              }
                            },
                          );
                        },
                      ),
              ),
              if (!compact)
                Container(
                  margin: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${l.sketch} · ${name(focus)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                          if (canReverse)
                            IconButton(
                              tooltip: l.reverseDirection,
                              isSelected: reverse == true,
                              selectedIcon: const Icon(
                                Icons.keyboard_double_arrow_left,
                              ),
                              icon: const Icon(Icons.swap_horiz_rounded),
                              onPressed: () {
                                setState(() => reversed = !(reverse ?? false));
                                if (active == focus.id && enabled) {
                                  a.reverse = reversed;
                                  s.change();
                                }
                              },
                            ),
                        ],
                      ),
                      SizedBox(
                        height: 34,
                        width: double.infinity,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: StripPreview(
                              focus,
                              animation,
                              MediaQuery.disableAnimationsOf(context),
                              level: level,
                              reverse: reverse ?? false,
                            ),
                          ),
                        ),
                      ),
                      view.slider(l.speed, speed, (v) {
                        setState(() => pendingSpeed = v);
                        animation.repeat(
                          period: Duration(milliseconds: (6600 - 54 * v)),
                        );
                        if (active == focus.id && enabled) {
                          a.speed = v;
                          s.change();
                        }
                      }),
                      view.slider(l.brightness, level, (v) {
                        setState(() => pendingLevel = v);
                        if (active == focus.id && enabled) {
                          a.level = v;
                          s.change();
                        }
                      }, tint: const Color(0xffffb454)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            tooltip: l.previous,
                            onPressed: rows.isEmpty ? null : () => step(-1),
                            icon: const Icon(Icons.skip_previous_rounded),
                          ),
                          IconButton.filled(
                            tooltip: active == focus.id
                                ? l.staticColor
                                : l.stripModes,
                            onPressed: !enabled || rows.isEmpty
                                ? null
                                : () {
                                    if (active == focus.id) {
                                      s.change(mode: Mode.solid);
                                    } else {
                                      choose(focus);
                                    }
                                  },
                            icon: Icon(
                              active == focus.id
                                  ? Icons.stop_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                          ),
                          IconButton(
                            tooltip: l.nextMode,
                            onPressed: rows.isEmpty ? null : () => step(1),
                            icon: const Icon(Icons.skip_next_rounded),
                          ),
                          if (active != null && active != focus.id)
                            IconButton(
                              onPressed: () => s.change(mode: Mode.solid),
                              tooltip: l.staticColor,
                              icon: const Icon(Icons.stop_circle_outlined),
                            ),
                          if (active == focus.id)
                            Flexible(child: view.saveButton()),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class StripPreview extends CustomPainter {
  final StripEffect effect;
  final Animation<double> animation;
  final bool still;
  final int level;
  final bool reverse;
  StripPreview(
    this.effect,
    this.animation,
    this.still, {
    this.level = 100,
    this.reverse = false,
  }) : super(repaint: still ? null : animation);

  static const _off = Colors.black;
  static const _tones = {
    'r': Color(0xffff0000),
    'g': Color(0xff00ff00),
    'b': Color(0xff0000ff),
    'y': Color(0xffffff00),
    'c': Color(0xff00ffff),
    'v': Color(0xffff00ff),
    'w': Colors.white,
    'k': _off,
  };
  late final _parts = effect.palette.split('_');
  late final _colors = _parts.first
      .replaceAll('7', 'rygcbvw')
      .replaceAll('6', 'rygcbv')
      .replaceAll('?', '')
      .split('')
      .map((key) => _tones[key]!)
      .toList();
  late final _background = _parts.length > 1 ? _tones[_parts[1]] : null;

  Color _sample(double phase, {bool blend = false}) {
    final position = (phase % 1) * _colors.length;
    final index = position.floor();
    final tone = _colors[index];
    return blend
        ? Color.lerp(tone, _colors[(index + 1) % _colors.length], position % 1)!
        : tone;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final group = effect.group, direction = effect.direction;
    final t = still ? 0.4 : animation.value;
    final phase = ((direction == 2 || direction == 4) != reverse) ? 1 - t : t;
    final background = _background;
    final frameColor = _sample(t);
    final fill = switch (group) {
      6 => frameColor,
      7 => still || (t * _colors.length) % 1 < 0.5 ? frameColor : _off,
      8 => _sample(t, blend: true),
      _ => null,
    };
    final brush = Paint();
    final count = max(8, size.width ~/ 6);
    final head = (phase * count).floor() % count;
    final pitch = size.width / count;
    final large = size.width > 100;
    final brightness = level / 100;
    for (int i = 0; i < count; i++) {
      final x = i / count;
      final f = ((direction >= 3 ? (x - .5).abs() * 2 : x) - phase) % 1;
      final tone = background != null
          ? (i == head ? frameColor : background)
          : fill ?? _sample(f, blend: group == 0 || group == 11);
      final strength = background != null || fill != null
          ? 1.0
          : switch (group) {
              1 || 4 => pow(1 - f, 3).toDouble(),
              3 || 12 => 1 - f,
              9 || 10 => .1 + .9 * pow(cos(3 * pi * f), 8),
              5 => .5 + .45 * cos(f * 6 * pi),
              _ => .65 + .35 * cos(f * 2 * pi),
            };
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset((i + .5) * pitch, size.height / 2),
          width: pitch * .73,
          height: 7 + 12 * strength,
        ),
        const Radius.circular(3),
      );
      if (large && tone != _off) {
        brush
          ..color = tone.withValues(alpha: .45 * brightness)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
        canvas.drawRRect(rect, brush);
      }
      brush
        ..maskFilter = null
        ..color = tone.withValues(alpha: (.22 + .78 * strength) * brightness);
      canvas.drawRRect(rect, brush);
    }
  }

  @override
  bool shouldRepaint(StripPreview old) =>
      old.effect != effect ||
      old.still != still ||
      old.level != level ||
      old.reverse != reverse;
}
