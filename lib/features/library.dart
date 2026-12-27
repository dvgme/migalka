part of '../app/app.dart';

extension Library on View {
  Future<void> apply(Mode m, [Scene? scene]) async {
    if (scene?.hardware != null) {
      await play(scene!);
      return;
    }
    if (!c.mounted) return;
    s.tap();
    s.power = true;
    s.change(mode: m, preset: scene);
  }

  String label(Mode m) => l.modes.split(',')[m.index];
  Widget modeButton(Mode m) {
    final selected = s.voice == null && a.hardware == null && a.mode == m;
    final scheme = Theme.of(c).colorScheme;
    final light = scheme.brightness == Brightness.light;
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => apply(m),
        child: SizedBox(
          height: max(88, 42 + MediaQuery.textScalerOf(c).scale(34)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 86,
                height: 26,
                child: CustomPaint(painter: _Signal(m, color(a.value), light)),
              ),
              const SizedBox(height: 5),
              Text(
                m == Mode.custom ? l.customEffect : label(m),
                style: Theme.of(c).textTheme.labelMedium?.copyWith(
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> effects() => [
    if (!s.canControl || s.mixed || s.supportsModes) launchpad(),
    if (a.hardware != null) ...[
      slider(l.speed, a.speed, (x) {
        a.speed = x;
        s.change();
      }),
      brightness(),
      saveButton(),
    ] else if (s.voice != null)
      brightness(),
    heading(l.appEffects),
    LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final minimumTileWidth = MediaQuery.textScalerOf(context).scale(102);
        final columns = (constraints.maxWidth / (minimumTileWidth + gap))
            .floor()
            .clamp(1, 3);
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final mode in Mode.values)
              SizedBox(width: width, child: modeButton(mode)),
          ],
        );
      },
    ),
    if (a.hardware == null && s.voice == null) ...[
      heading(l.speed),
      slider('×', a.speed, (v) {
        a.speed = v;
        s.change();
      }),
      brightness(),
      heading(l.palette),
      Wrap(
        children: [
          for (int i = 0; i < a.palette.length; i++)
            dot(a.palette[i], () {
              if (a.palette.length > 1) {
                a.palette.removeAt(i);
                s.change();
              }
            }),
          IconButton(
            tooltip: l.add,
            onPressed: () {
              a.palette.add(a.value);
              s.change();
            },
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      Text([Mode.custom, Mode.fade, Mode.random].map(label).join(' · ')),
      const SizedBox(height: 18),
      saveButton(),
    ],
  ];
  Widget saveButton() => FilledButton.icon(
    onPressed: () async {
      final name = await ask(l.name, '');
      if (name != null && c.mounted) {
        s.scenes.add(Scene.from(a.toJson())..name = name);
        s.changed();
        ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(l.saved)));
      }
    },
    icon: const Icon(Icons.add),
    label: Text(l.save),
  );
  List<Widget> library() {
    final rows = [...s.scenes]
      ..sort((x, y) => (y.star ? 1 : 0) - (x.star ? 1 : 0));
    return [
      saveButton(),
      if (rows.isNotEmpty) heading(l.mine),
      for (final t in rows)
        _SceneCover(
          t,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            textColor: Colors.white,
            iconColor: Colors.white,
            leading: CircleAvatar(
              radius: 10,
              backgroundColor: Colors.white70,
              child: CircleAvatar(radius: 9, backgroundColor: color(t.value)),
            ),
            title: Text(t.name),
            subtitle: Text(
              t.hardware == null
                  ? '${label(t.mode)} · ${t.level}%'
                  : '${l.stripModes} #${t.hardware} · ${l.speed} ${t.speed}%',
            ),
            onTap: () => apply(t.mode, t),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l.favorite,
                  onPressed: () {
                    t.star = !t.star;
                    s.changed();
                  },
                  icon: Icon(t.star ? Icons.favorite : Icons.favorite_border),
                ),
                PopupMenuButton<String>(
                  itemBuilder: (_) => [
                    for (final x in [l.edit, l.replace, l.delete])
                      PopupMenuItem(value: x, child: Text(x)),
                  ],
                  onSelected: (x) async {
                    if (x == l.edit) {
                      t.name = await ask(l.name, t.name) ?? t.name;
                    } else if (x == l.delete) {
                      if (await confirm('${l.delete} • ${t.name}?')) {
                        s.scenes.remove(t);
                      }
                    } else {
                      s.scenes[s.scenes.indexOf(t)] = Scene.from(a.toJson())
                        ..name = t.name
                        ..star = t.star;
                    }
                    s.changed();
                  },
                ),
              ],
            ),
          ),
        ),
      heading(l.library),
      LayoutBuilder(
        builder: (context, constraints) {
          final columns =
              constraints.maxWidth < 300 ||
                  MediaQuery.textScalerOf(context).scale(16) > 22
              ? 1
              : 2;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (index, t) in builtins.indexed)
                SizedBox(
                  width: (constraints.maxWidth - 12 * (columns - 1)) / columns,
                  child: _SceneCover(
                    t,
                    index: index,
                    child: InkWell(
                      onTap: () => apply(t.mode, t),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 120),
                        padding: const EdgeInsets.fromLTRB(12, 54, 10, 12),
                        alignment: Alignment.bottomLeft,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            width: 2,
                            color:
                                a.value == t.value &&
                                    a.mode == Mode.solid &&
                                    a.hardware == null &&
                                    s.voice == null
                                ? color(t.value)
                                : Colors.transparent,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color(t.value),
                                border: Border.all(color: Colors.white70),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                l.sceneTitles.split(',')[index],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ];
  }
}
