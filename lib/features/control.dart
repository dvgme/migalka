part of '../app/app.dart';

extension Controls on View {
  Widget dot(int n, VoidCallback action) {
    final tint = color(n);
    final selected = a.value == n;
    final scheme = Theme.of(c).colorScheme;
    return IconButton(
      tooltip: '#${_hexColor(n)}',
      padding: EdgeInsets.zero,
      onPressed: action,
      icon: Container(
        width: 30,
        height: 30,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? scheme.onSurface : Colors.transparent,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tint,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x35000000)),
          ),
          child: selected
              ? Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: tint.computeLuminance() > .4
                      ? Colors.black
                      : Colors.white,
                )
              : null,
        ),
      ),
    );
  }

  Widget controlPage() {
    final theme = Theme.of(c);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final targets = [
      (l.remoteTab, Icons.tune_rounded, 0),
      (l.effects, Icons.graphic_eq_rounded, 1),
      (l.presets, Icons.grid_view_rounded, 2),
      (l.settings, Icons.settings_outlined, 4),
    ];
    return Scaffold(
      backgroundColor: dark ? const Color(0xff0e0e0f) : scheme.surface,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: max(58, MediaQuery.textScalerOf(c).scale(24) + 22),
        backgroundColor: Colors.transparent,
        titleSpacing: 15,
        title: Align(
          alignment: AlignmentDirectional.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 550),
            child: Row(
              children: [
                const _MigalkaMark(size: 35),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.control,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      letterSpacing: -1,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _RemotePower(
                  active: s.canControl && s.power,
                  caption: s.canControl && s.power
                      ? l.powerOnLabel
                      : l.powerOffLabel,
                  label: s.power && s.canControl ? l.turnOff : l.turnOn,
                  onTap: s.canControl
                      ? () {
                          s.tap();
                          s.togglePower();
                        }
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              key: const PageStorageKey(0),
              padding: const EdgeInsets.fromLTRB(15, 4, 15, 16),
              children: [
                _controlConnection(),
                const SizedBox(height: 10),
                if (s.voice == null) ...[
                  _brightnessCard(),
                  const SizedBox(height: 9),
                ],
                _colorCard(),
                if (s.voice != null || a.hardware != null) _returnToStatic(),
                ..._colorDetails(),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: dark ? const Color(0xff141314) : scheme.surfaceContainerLow,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Row(
                children: [
                  for (final (label, icon, path) in targets)
                    Expanded(
                      child: _RemoteTab(
                        label: label,
                        icon: icon,
                        selected: path == 0,
                        onTap: () {
                          if (path == 0) return;
                          s.tap();
                          if (path == 4) {
                            c.push(paths[path]);
                          } else {
                            c.go(paths[path]);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controlConnection() {
    final theme = Theme.of(c);
    final scheme = theme.colorScheme;
    final activeName = s.grouped
        ? '${l.selectedStrips} · ${s.targets.length}'
        : b.active?.name;
    final detail = s.grouped
        ? s.targets.map((p) => p.name).join(' · ')
        : b.active != null
        ? s.canControl
              ? 'Bluetooth · ${l.connected}'
              : l.inspectOnly
        : b.status == 'idle'
        ? l.lightPreview
        : status;
    final title = activeName ?? l.idle;
    final action = activeName == null ? l.connect : l.changeStrip;
    final tile = InkWell(
      onTap: () => c.go(paths[3]),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 33,
              height: 33,
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                Icons.bluetooth_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      _RemoteDot(
                        s.canControl
                            ? theme.brightness == Brightness.dark
                                  ? const Color(0xffadcfad)
                                  : const Color(0xff416e49)
                            : scheme.outline,
                        size: 5,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              action,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 5),
            const Icon(Icons.chevron_right_rounded, size: 16),
          ],
        ),
      ),
    );
    return _RemotePanel(
      device: true,
      child: s.grouped && s.canControl
          ? _GroupBrightnessControl(
              studio: s,
              strips: s.targets.toList(growable: false),
              child: tile,
            )
          : tile,
    );
  }

  Widget _colorCard() {
    final theme = Theme.of(c);
    final scheme = theme.colorScheme;
    final code = '#${_hexColor(a.value)}';
    final tint = color(a.value);
    final names = l.remoteColorNames.split(',');
    final name = names[_remoteColorIndex(a.value)];
    return _RemotePanel(
      tint: tint,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 6, 11, 8),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _RemoteTag(l.lightColor),
                  ),
                ),
                Tooltip(
                  message: l.favorite,
                  child: _RemoteButton(
                    onTap: () {
                      s.tap();
                      s.scenes.add(
                        Scene(code, a.value, level: a.level, star: true),
                      );
                      s.changed();
                      ScaffoldMessenger.of(c)
                          .showSnackBar(SnackBar(content: Text(l.saved)));
                    },
                    child: const Icon(Icons.bookmark_border_rounded, size: 19),
                  ),
                ),
              ],
            ),
            Text(
              name,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: -.65,
              ),
            ),
            _ColorSector(
              value: a.value,
              label: l.lightColor,
              onChanged: (value) => s.change(value: value),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: _RemoteButton(
                    onTap: () => _editColor(hexFirst: true),
                    child: Row(
                      children: [
                        _RemoteDot(tint, size: 9),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            code,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontFamily: 'monospace',
                              letterSpacing: 1,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                _RemoteButton(
                  onTap: () => _editColor(hexFirst: false),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'RGB',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: .7,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 15,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Divider(height: 1, color: scheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  for (final (index, value) in _remotePalette.indexed)
                    Expanded(
                      child: _RemoteSwatch(
                        label: names[index],
                        value: value,
                        selected: a.value == value,
                        onTap: () => s.change(value: value),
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

  Future<void> _editColor({required bool hexFirst}) async {
    final value = await showDialog<int>(
      context: c,
      builder: (context) =>
          _ExactColorDialog(value: a.value, l: l, hexFirst: hexFirst),
    );
    if (value != null && c.mounted) s.change(value: value);
  }

  List<Widget> _colorDetails() {
    final values = channels(a.value, 'RGB', 100);
    return [
      heading(l.colorChannels),
      _RemotePanel(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          child: Column(
            children: [
              for (int i = 0; i < 3; i++)
                InkWell(
                  onTap: () => _editChannel(i),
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
            ],
          ),
        ),
      ),
      heading(l.quickColors),
      _RemotePanel(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          child: Wrap(
            alignment: WrapAlignment.spaceEvenly,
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
                dot(n, () => s.change(value: n)),
            ],
          ),
        ),
      ),
      heading(l.white),
      _RemotePanel(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          child: Wrap(
            alignment: WrapAlignment.spaceEvenly,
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
        ),
      ),
    ];
  }

  Future<void> _editChannel(int channel) async {
    final values = channels(a.value, 'RGB', 100);
    final value = await ask(
      'RGB'[channel],
      '${values[channel]}',
      valid: (text) =>
          RegExp(r'^[0-9]{1,3}$').hasMatch(text) && int.parse(text) <= 255,
    );
    if (value != null && c.mounted) {
      s.change(value: withChannel(a.value, channel, int.parse(value)));
    }
  }

  Widget _returnToStatic() => TextButton.icon(
    onPressed: () => s.change(mode: Mode.solid),
    icon: const Icon(Icons.stop_circle_outlined),
    label: Text(l.staticColor),
  );

  Widget _brightnessCard() {
    final name = s.controlsGroupBrightness ? l.groupBrightness : l.brightness;
    return _RemoteBrightness(
      name: name,
      value: a.level,
      onChanged: (level) {
        if (level != a.level) {
          a.level = level;
          s.change();
        }
      },
    );
  }
}

const _remotePalette = [
  0xffa65a,
  0xff6358,
  0xb6e86b,
  0x60e3c0,
  0x7d89ff,
  0xc88aff,
  0xffedda,
];

int _remoteColorIndex(int value) {
  final paletteIndex = _remotePalette.indexOf(value);
  if (paletteIndex >= 0) return paletteIndex;

  final hsv = HSVColor.fromColor(color(value));
  if (hsv.value < .12) return 7;
  if (hsv.saturation < .09) return hsv.value > .84 ? 8 : 9;
  return switch (hsv.hue) {
    < 12 || >= 345 => 10,
    < 43 => 0,
    < 72 => 11,
    < 157 => 12,
    < 195 => 3,
    < 250 => 13,
    < 294 => 14,
    _ => 15,
  };
}

String _hexColor(int value) =>
    value.toRadixString(16).padLeft(6, '0').toUpperCase();
