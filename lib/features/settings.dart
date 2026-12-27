part of '../app/app.dart';

extension PreferencesView on View {
  Widget section(List<Widget> children) => _Surface(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  void openStrip(Profile p) =>
      showDialog<void>(context: c, builder: (_) => StripSettings(p));
  Widget preference(
    String title,
    String detail,
    IconData icon,
    bool value,
    ValueChanged<bool> fn,
  ) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    secondary: Icon(icon),
    title: Text(title),
    subtitle: Text(detail),
    value: value,
    onChanged: (x) {
      fn(x);
      s.changed();
    },
  );
  List<Widget> settings() => [
    ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          const Positioned.fill(child: _AmberGlass()),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              leading: const _MigalkaMark(size: 44),
              textColor: Colors.white,
              iconColor: Colors.white,
              title: Text(
                'migalka',
                style: Theme.of(c).textTheme.headlineSmall
                    ?.copyWith(color: Colors.white),
              ),
              subtitle: Text(l.about),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => showAboutDialog(
                context: c,
                applicationName: 'migalka',
                applicationIcon: const _MigalkaMark(size: 42),
                applicationVersion: '1.1.0',
              ),
            ),
          ),
        ],
      ),
    ),
    heading(l.myStrips),
    section([
      if (s.devices.isEmpty)
        ListTile(
          leading: const Icon(Icons.add_circle_outline),
          title: Text(l.devices),
          subtitle: Text(l.deviceHelp),
          onTap: () => c.go(paths[3]),
        ),
      for (final p in s.devices)
        ListTile(
          leading: Icon(
            s.online(p) ? Icons.bluetooth_connected : Icons.light_outlined,
          ),
          title: Text(p.name),
          subtitle: Text(
            [
              s.online(p) ? l.connected : l.idle,
              if (p.pixels != null) '${l.pixels} · ${p.pixels}',
            ].join('  ·  '),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openStrip(p),
        ),
    ]),
    heading(l.basic),
    section([
      choice(
        l.language,
        s.lang,
        ['system', 'ru', 'en'],
        (v) => s.lang = v,
        [l.themes.split(',').first, 'Русский', 'English'],
      ),
      choice(
        l.theme,
        s.theme,
        ['system', 'light', 'dark'],
        (v) => s.theme = v,
        l.themes.split(','),
      ),
      toggle(l.haptic, s.haptic, (v) => s.haptic = v),
    ]),
    heading(l.behavior),
    section([
      preference(l.auto, l.reconnectHelp, Icons.bluetooth, s.auto, (v) {
        s.auto = v;
      }),
      preference(
        l.restore,
        l.restoreHelp,
        Icons.palette_outlined,
        s.restore,
        (v) => s.restore = v,
      ),
    ]),
    heading(l.more),
    section([
      ListTile(
        leading: const Icon(Icons.code),
        title: Text(l.advanced),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => c.push(paths[6]),
      ),
      ListTile(
        leading: const Icon(Icons.restart_alt),
        title: Text(l.reset),
        onTap: () async {
          if (await confirm('${l.reset}?\n${l.resetHelp}')) s.reset();
        },
      ),
    ]),
  ];
  List<Widget> developerTools() => [
    section([
      preference(
        l.developer,
        l.advancedHelp,
        Icons.developer_mode,
        s.developer,
        (v) => s.developer = v,
      ),
    ]),
    if (s.developer) ...[
      ListTile(
        leading: const Icon(Icons.bluetooth_searching),
        title: const Text('Bluetooth Inspector'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => c.push(paths[5]),
      ),
      heading(l.rate),
      slider(
        'Hz',
        s.hz,
        (v) {
          s.hz = v;
          s.changed();
        },
        min: 1,
        max: 30,
      ),
      for (final p in s.devices) ...[
        heading(p.name),
        section([
          SelectableText(p.id),
          choice(l.profile, p.driver, [
            for (final lamp in BleLamp.values) lamp.driver,
            'Generic RGB',
          ], (v) => p.driver = v),
          choice(l.localOrder, p.order, orders, (v) => p.order = v),
          for (final service in [true, false])
            ListTile(
              title: Text(service ? l.service : l.charId),
              subtitle: Text(service ? p.service : p.characteristic),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => field(p, service),
            ),
        ]),
      ],
    ],
  ];
}

class StripSettings extends ConsumerStatefulWidget {
  final Profile profile;
  const StripSettings(this.profile, {super.key});
  @override
  ConsumerState<StripSettings> createState() => _StripSettingsState();
}

class _StripSettingsState extends ConsumerState<StripSettings> {
  late final p = widget.profile;
  late final count = TextEditingController(text: p.pixels?.toString() ?? '');
  late String order = p.stripOrder;
  final form = GlobalKey<FormState>();
  String? message;
  @override
  void dispose() {
    count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(store), l = AppLocalizations.of(context)!;
    final v = View(context, s, l),
        connected = s.online(p),
        ready = connected && s.controllable(p);
    final melk = protocol(p) is MelkProtocol;
    final scheme = Theme.of(context).colorScheme;
    void update(String text) {
      setState(() {
        message = null;
        count.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      });
    }

    Future<void> save(bool send) async {
      FocusScope.of(context).unfocus();
      if (!form.currentState!.validate()) return;
      final n = int.parse(count.text);
      if (!send) {
        p.pixels = n;
        p.stripOrder = order;
        s.changed();
        s.save();
        setState(() => message = l.pending);
        return;
      }
      if (!await v.confirm(
            melk
                ? '${p.name}\n${l.pixels} · $n\n\n${l.melkLength}'
                : '${p.name}\n${l.pixels} · $n\n${l.wireOrder} · $order\n\n${l.sendLength}',
          ) ||
          !mounted) {
        return;
      }
      final ok = await s.applyStrip(p, n, order);
      if (mounted) setState(() => message = ok ? l.sent : l.interrupted);
    }

    final parsed = int.tryParse(count.text);
    return Dialog.fullscreen(
      child: PopScope(
        canPop: !s.uploading,
        child: Scaffold(
          appBar: _studioBar(
            context,
            leading: const CloseButton(),
            title: Text(l.stripSettings),
          ),
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
                  children: [
                    v.section([
                      ListTile(
                        leading: Icon(
                          connected
                              ? Icons.bluetooth_connected
                              : Icons.light_outlined,
                          color: scheme.primary,
                        ),
                        title: Text(
                          p.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(connected ? l.connected : l.idle),
                        trailing: IconButton(
                          tooltip: l.rename,
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () async {
                            final name = await v.ask(l.stripName, p.name);
                            if (name != null && mounted) {
                              p.name = name;
                              s.changed();
                            }
                          },
                        ),
                      ),
                      if (!connected)
                        TextButton.icon(
                          onPressed: s.busy ? null : () => s.connect(p),
                          icon: const Icon(Icons.link),
                          label: Text(l.connect),
                        ),
                      v.toggle(l.deviceAuto, p.auto, (x) {
                        p.auto = x;
                        if (x) {
                          s.auto = true;
                          if (connected) s.last = p.id;
                        }
                        s.links[p.id]?.transport.schedule();
                      }),
                    ]),
                    if (protocol(p) is EffectProtocol) ...[
                      v.heading(l.pixels),
                      v.section([
                        const SizedBox(height: 12),
                        Text(
                          l.pixelHelp,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 16),
                        Form(
                          key: form,
                          child: Row(
                            children: [
                              IconButton.filledTonal(
                                tooltip: '−1',
                                onPressed:
                                    s.uploading || parsed == null || parsed <= 1
                                    ? null
                                    : () => update('${parsed - 1}'),
                                icon: const Icon(Icons.remove),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: count,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall,
                                  enabled: !s.uploading,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(4),
                                  ],
                                  onChanged: (_) =>
                                      setState(() => message = null),
                                  decoration: const InputDecoration(
                                    hintText: '1–1024',
                                    errorMaxLines: 3,
                                  ),
                                  validator: (text) {
                                    final n = int.tryParse(text ?? '') ?? 0;
                                    return n > 0 && n <= 1024
                                        ? null
                                        : l.pixelRange;
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: '+1',
                                onPressed: s.uploading || (parsed ?? 0) >= 1024
                                    ? null
                                    : () => update('${(parsed ?? 0) + 1}'),
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final n in [30, 60, 100, 150, 300])
                              ChoiceChip(
                                showCheckmark: false,
                                label: Text('$n'),
                                selected: parsed == n,
                                onSelected: s.uploading
                                    ? null
                                    : (_) => update('$n'),
                              ),
                          ],
                        ),
                        if (!melk)
                          ListTile(
                            title: Text(l.wireOrder),
                            trailing: DropdownButton<String>(
                              value: order,
                              items: [
                                for (final x in LedDmx03.stripOrders)
                                  DropdownMenuItem(value: x, child: Text(x)),
                              ],
                              onChanged: s.uploading
                                  ? null
                                  : (x) => setState(() {
                                      order = x!;
                                      message = null;
                                    }),
                            ),
                          ),
                        if (!melk)
                          Text(
                            l.orderHelp,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        if (p.appliedPixels != null)
                          Text(
                            '${l.lastSent} · ${p.appliedPixels}${melk ? '' : ' · ${p.appliedOrder}'}',
                          ),
                        const SizedBox(height: 12),
                        if (!ready) Text(l.offlineNote),
                        if (s.uploading)
                          const LinearProgressIndicator()
                        else ...[
                          if (ready)
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () => save(true),
                                icon: const Icon(Icons.bluetooth),
                                label: Text(l.applyStrip),
                              ),
                            ),
                          TextButton(
                            onPressed: () => save(false),
                            child: Text(l.saveLocal),
                          ),
                        ],
                        if (message != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              message!,
                              style: TextStyle(
                                color: message == l.interrupted
                                    ? scheme.error
                                    : scheme.primary,
                              ),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 14),
                      v.section([
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          leading: const Icon(Icons.brightness_6_outlined),
                          title: Text(l.stripBrightness),
                          subtitle: Text('${p.minimum}% – ${p.maximum}%'),
                          children: [
                            Text(l.stripBrightnessHelp),
                            RangeSlider(
                              min: 1,
                              max: 100,
                              divisions: 99,
                              values: RangeValues(
                                p.minimum.toDouble(),
                                p.maximum.toDouble(),
                              ),
                              labels: RangeLabels(
                                '${p.minimum}%',
                                '${p.maximum}%',
                              ),
                              onChanged: (range) {
                                if (range.start.round() >= range.end.round()) {
                                  return;
                                }
                                p.minimum = range.start.round();
                                p.maximum = range.end.round();
                                if (ready && s.power && s.voice == null) {
                                  s.render(only: p);
                                }
                                s.changed();
                              },
                            ),
                          ],
                        ),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          leading: const Icon(Icons.palette_outlined),
                          title: Text(l.calibrate),
                          children: [
                            Text(l.calibrateHelp),
                            for (final (i, key) in ['R', 'G', 'B'].indexed)
                              v.slider(
                                l.colorNames.split(',')[i],
                                p.gain[key]!,
                                (x) {
                                  p.gain[key] = x;
                                  if (ready &&
                                      s.power &&
                                      s.scene.hardware == null &&
                                      s.voice == null) {
                                    s.render(only: p);
                                  }
                                  s.changed();
                                },
                                tint: [
                                  Colors.redAccent,
                                  Colors.green,
                                  Colors.blue,
                                ][i],
                              ),
                          ],
                        ),
                      ]),
                    ],
                    const SizedBox(height: 20),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.error,
                      ),
                      onPressed: s.busy || s.uploading
                          ? null
                          : () async {
                              if (!await v.confirm(
                                    '${l.forget} • ${p.name}?',
                                  ) ||
                                  !mounted) {
                                return;
                              }
                              await s.forget(p);
                              if (context.mounted) Navigator.pop(context);
                            },
                      icon: const Icon(Icons.link_off),
                      label: Text(l.forget),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
