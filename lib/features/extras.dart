part of '../app/app.dart';

extension Tools on View {
  bool get lightPanel => Theme.of(c).brightness == Brightness.light;
  Color get panelInk => lightPanel ? const Color(0xff161734) : Colors.white;
  Widget portal(String title, IconData icon, Widget child) => Expanded(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(19),
      child: Stack(
        children: [
          Positioned.fill(
            child: _Artwork(child is MusicPanel ? 5 : 6, light: lightPanel),
          ),
          Material(
            color: lightPanel ? Colors.transparent : const Color(0x43020820),
            child: InkWell(
              onTap: () => showDialog<void>(context: c, builder: (_) => child),
              child: Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: lightPanel
                        ? const [Colors.white, Color(0x55ffffff)]
                        : const [Color(0xe005071c), Color(0x2005071c)],
                  ),
                ),
                child: Row(
                  children: [
                    Icon(icon, size: 18, color: panelInk),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: panelInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  Widget launchpad() => Column(
    children: [
      if (s.mixed)
        Text(l.mixedHint)
      else
        InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: () => showDialog<void>(
            context: c,
            builder: (_) => const HardwarePanel(),
          ),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: LinearGradient(
                colors: lightPanel
                    ? const [
                        Color(0xffe4e0ff),
                        Color(0xffd7efff),
                        Color(0xffd2f6f1),
                      ]
                    : const [
                        Color(0xff30216a),
                        Color(0xff192644),
                        Color(0xff10433f),
                      ],
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.stripModes,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 19,
                          color: panelInk,
                        ),
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded, color: panelInk),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: StripPreview(
                      (s.melk ? melkCatalog : catalog).firstWhere(
                        (e) => e.id == a.hardware,
                        orElse: () => catalog[2],
                      ),
                      const AlwaysStoppedAnimation(.6),
                      true,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    a.hardware == null
                        ? (s.melk ? '212 + Auto' : '210 + Auto')
                        : '#${a.hardware}   •   ${l.speed} ${a.speed}%   •   ${l.brightness} ${a.level}%',
                    style: TextStyle(
                      color: panelInk.withValues(alpha: .8),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 12),
      Row(
        children: [
          portal(l.music, Icons.graphic_eq, const MusicPanel()),
          const SizedBox(width: 10),
          if (!s.melk && !s.grouped)
            portal(l.schedule, Icons.schedule_rounded, const SchedulePanel()),
        ],
      ),
    ],
  );
}

class MusicPanel extends ConsumerWidget {
  const MusicPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(store), l = AppLocalizations.of(context)!;
    final v = View(context, s, l);
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: _artBar(
          context,
          5,
          leading: const CloseButton(),
          title: Text(l.music),
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          children: [
            v.heading(l.microphone),
            Text(
              s.mixed
                  ? l.mixedHint
                  : s.supportsModes
                  ? l.voiceHelp
                  : l.connectStrip,
            ),
            const SizedBox(height: 14),
            for (int start in [0, if (s.melk) 4])
              Row(
                children: [
                  for (int i = start; i < start + 4; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: FilledButton.tonal(
                          onPressed: !s.supportsModes
                              ? null
                              : () => s.listenToMusic(i),
                          style: FilledButton.styleFrom(
                            foregroundColor: s.voice == i
                                ? Theme.of(context).colorScheme.onPrimary
                                : null,
                            backgroundColor: s.voice == i
                                ? Theme.of(context).colorScheme.primary
                                : null,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                [
                                  Icons.waves,
                                  Icons.equalizer,
                                  Icons.multitrack_audio,
                                  Icons.graphic_eq,
                                ][i % 4],
                              ),
                              Text('${i + 1}'),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            if (s.voice != null) ...[
              v.slider(l.sensitivity, s.sensitivity, (x) {
                s.sensitivity = x;
                s.render();
                s.changed();
              }),
              v.brightness(),
            ],
          ],
        ),
      ),
    );
  }
}

class SchedulePanel extends ConsumerWidget {
  const SchedulePanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(store),
        l = AppLocalizations.of(context)!,
        p = s.ble.active;
    final v = View(context, s, l), days = l.weekdays.split(',');
    final items = s.schedules[p?.id] ?? <StripAlarm>[];
    void update(List<StripAlarm> rows) {
      if (p != null) {
        s.schedules[p.id] = rows;
        s.changed();
      }
    }

    Future<void> edit([int? index]) async {
      final old = index == null ? null : items[index];
      var mask = old?.days ?? 127, on = old?.on ?? false;
      var time = old == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: old.minutes ~/ 60, minute: old.minutes % 60);
      final result = await showDialog<StripAlarm>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => AlertDialog(
            title: Text(l.schedule),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime: time,
                      );
                      if (t != null && ctx.mounted) refresh(() => time = t);
                    },
                    child: Text(
                      time.format(ctx),
                      style: Theme.of(ctx).textTheme.headlineMedium,
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(on ? l.turnOn : l.turnOff),
                    value: on,
                    onChanged: (x) => refresh(() => on = x),
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final i in [1, 2, 3, 4, 5, 6, 0])
                        ChoiceChip(
                          showCheckmark: false,
                          label: Text(days[i]),
                          selected: mask & (1 << i) != 0,
                          onSelected: (_) => refresh(() => mask ^= 1 << i),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l.cancel),
              ),
              FilledButton(
                onPressed: mask == 0
                    ? null
                    : () => Navigator.pop(
                        ctx,
                        StripAlarm(on, time.hour * 60 + time.minute, mask),
                      ),
                child: Text(l.save),
              ),
            ],
          ),
        ),
      );
      if (result == null || !context.mounted || p != s.ble.active) return;
      final rows = [...items];
      if (index == null) {
        rows.add(result);
      } else {
        rows[index] = result;
      }
      update(rows);
    }

    return Dialog.fullscreen(
      child: PopScope(
        canPop: !s.uploading,
        child: Scaffold(
          appBar: _artBar(
            context,
            6,
            leading: const CloseButton(),
            title: Text(l.schedule),
          ),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (s.grouped)
                Text(l.oneSchedule)
              else if (!s.supportsModes || s.melk)
                Text(l.connectStrip)
              else ...[
                Text(p!.name, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                Text(l.draft),
                for (final (i, row) in items.indexed)
                  ListTile(
                    onTap: s.uploading ? null : () => edit(i),
                    leading: Icon(
                      row.on ? Icons.wb_sunny_outlined : Icons.bedtime_outlined,
                    ),
                    title: Text(
                      '${TimeOfDay(hour: row.minutes ~/ 60, minute: row.minutes % 60).format(context)} · ${row.on ? l.turnOn : l.turnOff}',
                    ),
                    subtitle: Text(
                      [
                        for (final j in [1, 2, 3, 4, 5, 6, 0])
                          if (row.days & (1 << j) != 0) days[j],
                      ].join('  '),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: s.uploading
                          ? null
                          : () => update([...items]..removeAt(i)),
                    ),
                  ),
                const SizedBox(height: 16),
                if (s.uploading)
                  const LinearProgressIndicator()
                else ...[
                  OutlinedButton.icon(
                    onPressed: items.length >= 15 ? null : () => edit(),
                    icon: const Icon(Icons.add),
                    label: Text(l.addEvent),
                  ),
                  FilledButton(
                    onPressed: () async {
                      if (!await v.confirm(
                            items.isEmpty ? l.clearSchedule : l.replaceSchedule,
                          ) ||
                          !context.mounted ||
                          s.ble.active != p) {
                        return;
                      }
                      final ok = await s.upload(p, items);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(ok ? l.saved : l.interrupted)),
                        );
                      }
                    },
                    child: Text(l.upload),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
