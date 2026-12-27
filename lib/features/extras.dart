part of '../app/app.dart';

extension Tools on View {
  Widget portal(String title, IconData icon, Widget child) => Expanded(
    child: _Surface(
      child: InkWell(
        onTap: () => showDialog<void>(context: c, builder: (_) => child),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              _IconTile(icon),
              const SizedBox(width: 8),
              Expanded(child: Text(title)),
            ],
          ),
        ),
      ),
    ),
  );

  Widget launchpad() {
    final showMusic = !s.canControl || s.mixed || s.supportsMusic;
    final showSchedule =
        !s.grouped && (!s.canControl || s.scheduleController != null);
    final modes = s.stripModes, activeMode = s.activeStripMode;
    return Column(
      children: [
        if (s.mixed && !s.supportsModes)
          Text(l.mixedHint)
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                const Positioned.fill(child: _AmberGlass()),
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: () => showDialog<void>(
                      context: c,
                      builder: (_) => const HardwarePanel(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l.stripModes,
                                  style: Theme.of(c).textTheme.titleMedium
                                      ?.copyWith(color: Colors.white),
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 32,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: StripPreview(
                                modes.firstWhere(
                                  (e) => e.id == activeMode,
                                  orElse: () => modes.first,
                                ),
                                const AlwaysStoppedAnimation(.6),
                                true,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            activeMode == null
                                ? '${modes.length - 1} + ${l.groups.split(',').last}'
                                : '#$activeMode · ${l.speed} ${a.speed}% · ${l.brightness} ${a.level}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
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
        if (showMusic || showSchedule) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              if (showMusic)
                portal(l.music, Icons.graphic_eq, const MusicPanel()),
              if (showMusic && showSchedule) const SizedBox(width: 10),
              if (showSchedule)
                portal(
                  l.schedule,
                  Icons.schedule_rounded,
                  const SchedulePanel(),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class MusicPanel extends ConsumerWidget {
  const MusicPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(store), l = AppLocalizations.of(context)!;
    final v = View(context, s, l);
    final modes = s.musicModes;
    final shownModes = modes == 0 ? 4 : modes;
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: _studioBar(
          context,
          leading: const CloseButton(),
          title: Text(l.music),
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          children: [
            v.heading(l.microphone),
            Text(
              s.mixed
                  ? l.mixedMusicHint
                  : s.supportsMusic
                  ? l.voiceHelp
                  : l.connectStrip,
            ),
            const SizedBox(height: 14),
            for (int start = 0; start < shownModes; start += 4)
              Row(
                children: [
                  for (int i = start; i < min(start + 4, shownModes); i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: FilledButton.tonal(
                          onPressed: i >= modes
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
              const SizedBox(height: 14),
              v.fullWidthSlider(l.sensitivity, s.sensitivity, (value) {
                s.sensitivity = value;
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
    final driver = s.scheduleController;
    final separateTimers = driver?.separatePowerTimers ?? false;
    final items = s.schedules[p?.id] ?? <StripAlarm>[];
    void update(List<StripAlarm> rows) {
      if (p != null) {
        s.schedules[p.id] = rows;
        s.changed();
      }
    }

    Future<void> edit({int? index, bool? powerState}) async {
      final old = index == null ? null : items[index];
      var mask = old?.days ?? 127, on = powerState ?? old?.on ?? false;
      var time = old == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: old.minutes ~/ 60, minute: old.minutes % 60);
      final result = await showDialog<StripAlarm>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => AlertDialog(
            title: Text(
              powerState == null
                  ? l.schedule
                  : on
                  ? l.turnOn
                  : l.turnOff,
            ),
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
                  if (powerState == null)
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
          appBar: _studioBar(
            context,
            leading: const CloseButton(),
            title: Text(l.schedule),
          ),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (s.grouped)
                Text(l.oneSchedule)
              else if (p == null || driver == null)
                Text(l.connectStrip)
              else ...[
                Text(p.name, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                Text(l.draft),
                if (separateTimers) Text(l.lotusTimerSlots),
                for (final (i, row) in items.indexed)
                  ListTile(
                    onTap: s.uploading
                        ? null
                        : () => edit(
                            index: i,
                            powerState: separateTimers ? row.on : null,
                          ),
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
                  if (separateTimers)
                    for (final on in [true, false])
                      if (!items.any((row) => row.on == on))
                        OutlinedButton.icon(
                          onPressed: () => edit(powerState: on),
                          icon: const Icon(Icons.add),
                          label: Text(on ? l.addTurnOn : l.addTurnOff),
                        ),
                  if (!separateTimers)
                    OutlinedButton.icon(
                      onPressed: items.length >= driver.alarmLimit
                          ? null
                          : () => edit(),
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
