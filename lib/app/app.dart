import 'dart:math';

import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../core/protocol.dart';
import '../core/ble.dart';
import '../features/effects.dart';
import '../features/catalog.dart';
import 'store.dart';
part 'art.dart';
part '../features/control.dart';
part '../features/group_brightness.dart';
part '../features/remote_widgets.dart';
part '../features/hardware.dart';
part '../features/extras.dart';
part '../features/library.dart';
part '../features/devices.dart';
part '../features/settings.dart';

const paths = [
  '/',
  '/effects',
  '/presets',
  '/devices',
  '/settings',
  '/inspector',
  '/developer',
];
final router = GoRouter(
  routes: [
    for (int i = 0; i < paths.length; i++)
      GoRoute(
        path: paths[i],
        builder: (_, state) => Panel(paths.indexOf(state.uri.path)),
      ),
  ],
);

class Migalka extends ConsumerWidget {
  const Migalka({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (lang, theme) = ref.watch(store.select((s) => (s.lang, s.theme)));

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'migalka',
      routerConfig: router,
      locale: lang == 'system' ? null : Locale(lang),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      themeMode: ThemeMode.values.byName(theme),
      theme: _studioTheme(Brightness.light),
      darkTheme: _studioTheme(Brightness.dark),
      themeAnimationDuration: Duration.zero,
    );
  }
}

class Panel extends ConsumerWidget {
  final int index;
  const Panel(this.index, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(store);
    return View(context, s, AppLocalizations.of(context)!).page(index);
  }
}

class View {
  final BuildContext c;
  final Studio s;
  final AppLocalizations l;
  View(this.c, this.s, this.l);
  Scene get a => s.scene;
  Ble get b => s.ble;
  String get status =>
      {
        'idle': l.idle,
        'connecting': l.connecting,
        'connected': l.connected,
        'lost': l.lost,
        'permission': l.permission,
        'off': l.off,
      }[b.status] ??
      l.idle;
  Widget page(int i) {
    if (i == 0) return controlPage();
    final names = [
      l.control,
      l.effects,
      l.presets,
      l.devices,
      l.settings,
      'Bluetooth Inspector',
      l.advanced,
    ];
    const icons = [
      Icons.tune_rounded,
      Icons.graphic_eq_rounded,
      Icons.grid_view_rounded,
      Icons.bluetooth_rounded,
    ];
    return Scaffold(
      appBar: _studioBar(
        c,
        title: Text(names[i]),
        actions: [
          if (i < 4)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 18),
              child: IconButton.outlined(
                tooltip: l.settings,
                onPressed: () => c.push(paths[4]),
                icon: const Icon(Icons.settings_outlined, size: 20),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: i >= 4,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              key: PageStorageKey(i),
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              children: [
                if (i == 1) ...[
                  _connections(showPower: true),
                  const SizedBox(height: 12),
                ] else if (i == 2 && b.active != null) ...[
                  _connections(),
                  const SizedBox(height: 12),
                ],
                ...switch (i) {
                  1 => effects(),
                  2 => library(),
                  3 => devices(),
                  4 => settings(),
                  5 => inspector(),
                  _ => developerTools(),
                },
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: i >= 4
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Theme.of(c).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: NavigationBar(
                selectedIndex: i,
                onDestinationSelected: (j) {
                  s.tap();
                  c.go(paths[j]);
                },
                destinations: [
                  for (int j = 0; j < 4; j++)
                    NavigationDestination(
                      icon: Icon(icons[j]),
                      label: names[j],
                    ),
                ],
              ),
            ),
    );
  }

  Widget _connections({bool showPower = false}) {
    final scheme = Theme.of(c).colorScheme;
    final activeName = s.grouped
        ? '${l.selectedStrips} · ${s.targets.length}'
        : b.active?.name;
    final detail = s.grouped
        ? s.targets.map((p) => p.name).join(' · ')
        : b.active == null || s.canControl
        ? status
        : l.inspectOnly;
    return _Surface(
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 3, 10, 3),
        leading: _IconTile(
          s.canControl ? Icons.bluetooth_connected : Icons.bluetooth_rounded,
          active: s.canControl,
        ),
        title: Text(activeName ?? l.devices),
        subtitle: Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
        onTap: () => c.go(paths[3]),
        trailing: showPower
            ? IconButton(
                tooltip: l.power,
                isSelected: s.canControl && s.power,
                style: IconButton.styleFrom(
                  backgroundColor: s.canControl && s.power
                      ? scheme.primary
                      : scheme.surfaceContainerHigh,
                  foregroundColor: s.power
                      ? scheme.onPrimary
                      : scheme.onSurface,
                  disabledBackgroundColor: scheme.surfaceContainerHigh,
                ),
                onPressed: s.canControl
                    ? () {
                        s.tap();
                        s.togglePower();
                      }
                    : null,
                icon: const Icon(Icons.power_settings_new_rounded),
              )
            : const Icon(Icons.chevron_right_rounded),
      ),
    );
  }

  Widget heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(text, style: Theme.of(c).textTheme.titleMedium),
  );

  Widget slider(
    String name,
    int value,
    ValueChanged<int> set, {
    int min = 0,
    int max = 100,
    Color? tint,
  }) => Row(
    children: [
      if (max == 255) SizedBox(width: 16, child: Text(name)) else Text(name),
      Expanded(
        child: Slider(
          activeColor:
              tint != null && Theme.of(c).brightness == Brightness.light
              ? Color.lerp(tint, Colors.black, .25)
              : tint,
          min: min.toDouble(),
          max: max.toDouble(),
          value: value.toDouble(),
          onChanged: (v) => set(v.round()),
        ),
      ),
      SizedBox(
        width: MediaQuery.textScalerOf(c).scale(max == 100 ? 46 : 36),
        child: Text(
          '$value${max == 100 ? '%' : ''}',
          textAlign: TextAlign.end,
          style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
        ),
      ),
    ],
  );
  Widget fullWidthSlider(
    String name,
    int value,
    ValueChanged<int> set, {
    Color? tint,
  }) => Column(
    children: [
      Row(
        children: [
          Expanded(child: Text(name)),
          Text(
            '$value%',
            style: const TextStyle(
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
      SizedBox(
        height: 56,
        child: SliderTheme(
          data: SliderTheme.of(c).copyWith(
            trackHeight: 10,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12),
          ),
          child: Semantics(
            label: name,
            child: Slider(
              activeColor:
                  tint != null && Theme.of(c).brightness == Brightness.light
                  ? Color.lerp(tint, Colors.black, .25)
                  : tint,
              max: 100,
              value: value.toDouble(),
              onChanged: (v) {
                final percent = v.round();
                if (percent != value) set(percent);
              },
            ),
          ),
        ),
      ),
    ],
  );
  Widget brightness() => Column(
    children: [
      if (s.voice == null) _brightnessCard(),
      if (a.hardware != null || s.voice != null) _returnToStatic(),
    ],
  );
  Widget toggle(String label, bool value, ValueChanged<bool> fn) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: value,
        onChanged: (v) {
          fn(v);
          s.changed();
        },
      );
  Widget choice(
    String label,
    String current,
    List<String> options,
    ValueChanged<String> set, [
    List<String>? titles,
  ]) => ListTile(
    title: Text(label),
    trailing: DropdownButton<String>(
      value: current,
      underline: const SizedBox(),
      items: [
        for (int i = 0; i < options.length; i++)
          DropdownMenuItem(
            value: options[i],
            child: Text(titles?[i] ?? options[i]),
          ),
      ],
      onChanged: (v) {
        set(v!);
        s.changed();
      },
    ),
  );
  Future<bool> confirm(String message) async =>
      await showDialog<bool>(
        context: c,
        builder: (ctx) => AlertDialog(
          content: Text(message),
          actions: [
            TextButton(onPressed: () => ctx.pop(false), child: Text(l.cancel)),
            FilledButton(onPressed: () => ctx.pop(true), child: Text(l.ok)),
          ],
        ),
      ) ??
      false;
  Future<String?> ask(
    String label,
    String initial, {
    bool Function(String)? valid,
  }) async {
    String value = initial;
    final key = GlobalKey<FormState>();
    return showDialog<String>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: Form(
          key: key,
          child: TextFormField(
            initialValue: initial,
            autofocus: true,
            onChanged: (v) => value = v.trim(),
            validator: (_) =>
                (valid?.call(value) ?? value.isNotEmpty) ? null : l.invalid,
          ),
        ),
        actions: [
          TextButton(onPressed: () => ctx.pop(), child: Text(l.cancel)),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) ctx.pop(value);
            },
            child: Text(l.ok),
          ),
        ],
      ),
    );
  }
}
