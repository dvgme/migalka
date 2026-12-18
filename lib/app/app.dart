import 'dart:math';

import 'package:flutter/material.dart';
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
    final (lang, theme, n) = ref.watch(
      store.select((s) => (s.lang, s.theme, s.accent)),
    );
    ThemeData style(Brightness b) {
      final dark = b == Brightness.dark;
      final scheme =
          ColorScheme.fromSeed(
            seedColor: dark ? color(n) : const Color(0xff6047cc),
            brightness: b,
          ).copyWith(
            surface: dark ? null : Colors.white,
            surfaceContainerLow: dark ? null : Colors.white,
            surfaceContainerHigh: dark ? null : const Color(0xffe6e8f7),
            onSurface: dark ? null : const Color(0xff171934),
            onSurfaceVariant: dark ? null : const Color(0xff494c69),
          );
      return ThemeData(
        colorScheme: scheme,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: scheme.surfaceContainerHigh.withValues(alpha: .55),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: BorderSide.none,
          ),
        ),
        chipTheme: ChipThemeData(
          side: BorderSide.none,
          shape: const StadiumBorder(),
          backgroundColor: scheme.surfaceContainerHigh,
          selectedColor: scheme.primaryContainer,
        ),
        sliderTheme: const SliderThemeData(
          trackHeight: 7,
          thumbShape: RoundSliderThumbShape(enabledThumbRadius: 9),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
        ),
        scaffoldBackgroundColor: dark
            ? const Color(0xff080b18)
            : const Color(0xfff3f5fc),
        appBarTheme: AppBarTheme(
          systemOverlayStyle: dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 72,
          backgroundColor: dark ? const Color(0xff101529) : Colors.white,
        ),
        listTileTheme: const ListTileThemeData(
          contentPadding: EdgeInsets.symmetric(horizontal: 6),
        ),
      );
    }

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Migalka',
      routerConfig: router,
      locale: lang == 'system' ? null : Locale(lang),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      themeMode: ThemeMode.values.byName(theme),
      theme: style(Brightness.light),
      darkTheme: style(Brightness.dark),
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
    final names = [
      l.control,
      l.effects,
      l.presets,
      l.devices,
      l.settings,
      'Bluetooth Inspector',
      l.advanced,
    ];
    final icons = [
      Icons.tune_rounded,
      Icons.waves,
      Icons.bookmarks_outlined,
      Icons.bluetooth,
    ];
    return Scaffold(
      appBar: _artBar(
        c,
        i < 5 ? i : 7,
        title: Text(
          names[i],
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: -.6,
            fontSize: 25,
          ),
        ),
        actions: [
          if (i < 4)
            IconButton(
              tooltip: l.settings,
              onPressed: () => c.push(paths[4]),
              icon: const Icon(Icons.settings_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              key: PageStorageKey(i),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
              children: [
                if (i < 4) ...[
                  ListTile(
                    dense: true,
                    tileColor: Theme.of(c).colorScheme.surfaceContainerHigh
                        .withValues(alpha: .58),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 2,
                    ),
                    iconColor: s.canControl
                        ? Theme.of(c).colorScheme.primary
                        : null,
                    onTap: i == 3 ? null : () => c.go(paths[3]),
                    leading: const Icon(Icons.bluetooth),
                    title: Text(
                      s.grouped
                          ? "${l.selectedStrips} · ${s.targets.length}"
                          : b.active?.name ?? status,
                    ),
                    subtitle: b.active == null
                        ? null
                        : Text(
                            s.grouped
                                ? s.targets.map((p) => p.name).join(" · ")
                                : s.canControl
                                ? status
                                : l.inspectOnly,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                    trailing: i < 2
                        ? IconButton.filled(
                            tooltip: l.power,
                            isSelected: s.power,
                            onPressed: !s.canControl
                                ? null
                                : () {
                                    s.tap();
                                    s.power = !s.power;
                                    s.change(mode: Mode.solid);
                                  },
                            icon: Icon(
                              s.power
                                  ? Icons.power_settings_new
                                  : Icons.power_off,
                              color: s.canControl
                                  ? Theme.of(c).colorScheme.onPrimary
                                  : null,
                            ),
                          )
                        : null,
                  ),
                  if (i == 1) const SizedBox(height: 14),
                ],
                ...switch (i) {
                  0 => control(),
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
          : NavigationBar(
              selectedIndex: i,
              onDestinationSelected: (j) {
                s.tap();
                c.go(paths[j]);
              },
              destinations: [
                for (int j = 0; j < 4; j++)
                  NavigationDestination(icon: Icon(icons[j]), label: names[j]),
              ],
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
  Widget brightness() => Column(
    children: [
      if (s.voice == null)
        slider(l.brightness, a.level, (v) {
          a.level = v;
          s.change();
        }, tint: const Color(0xffffb454)),
      if (a.hardware != null || s.voice != null)
        TextButton.icon(
          onPressed: () => s.change(mode: Mode.solid),
          icon: const Icon(Icons.stop_circle_outlined),
          label: Text(l.staticColor),
        ),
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
