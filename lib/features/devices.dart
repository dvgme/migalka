part of '../app/app.dart';

enum _GroupAction { rename, update, remove }

extension Devices on View {
  Widget connection(Profile p) => IconButton(
    tooltip: s.online(p) ? l.disconnect : l.connect,
    onPressed: s.busy
        ? null
        : () async {
            if (s.online(p)) return s.disconnect(p);
            if (!s.devices.any((saved) => saved.id == p.id)) {
              if (!await confirm('${p.name}\n\n${l.warning}') || !c.mounted) {
                return;
              }
            }
            await s.connect(p);
          },
    icon: Icon(s.online(p) ? Icons.link_off : Icons.link),
  );
  List<Widget> groupControls() {
    final ready = s.connected.where(s.controllable).toList();
    final canSaveGroup = !s.busy && s.targets.where(s.controllable).length > 1;
    return [
      if (s.devices.length > 1 && s.devices.any((p) => !s.online(p)))
        FilledButton.tonalIcon(
          onPressed: s.busy
              ? null
              : () async {
                  for (final p in s.devices.toList()) {
                    if (!s.online(p)) await s.connect(p);
                  }
                  final all = s.connected.where(s.controllable).toList();
                  if (all.isNotEmpty) s.select(all);
                },
          icon: const Icon(Icons.bluetooth_connected),
          label: Text(l.connectAll),
        ),
      if (ready.length > 1) ...[
        heading(l.groupControl),
        section([
          Text(l.groupHint, style: Theme.of(c).textTheme.bodySmall),
          for (final p in ready)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.name),
              value: s.selected.contains(p.id),
              onChanged: s.busy
                  ? null
                  : (v) {
                      if (v == true) {
                        s.select([...s.targets.where(s.controllable), p]);
                      } else if (s.grouped) {
                        s.select(s.targets.where((x) => x != p));
                      }
                    },
            ),
          TextButton(
            onPressed: s.busy ? null : () => s.select(ready),
            child: Text(l.selectAll),
          ),
        ]),
        if (s.mixed && !s.supportsModes)
          Text(l.mixedHint)
        else if (s.mixedModeCatalogs)
          Text(l.commonStripModes),
      ],
      if (s.groups.isNotEmpty || canSaveGroup) ...[
        heading(l.savedGroups),
        section([
          for (final entry in s.groups.entries)
            ListTile(
              key: ValueKey(('group', entry.key)),
              leading: const Icon(Icons.workspaces_outline),
              title: Text(entry.key),
              subtitle: Text(
                s.devices
                    .where((p) => entry.value.contains(p.id))
                    .map((p) => p.name)
                    .join(' · '),
              ),
              onTap: s.busy ? null : () => _openSavedGroup(entry.key),
              trailing: PopupMenuButton<_GroupAction>(
                enabled: !s.busy,
                onSelected: (action) => _editGroup(entry.key, action),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _GroupAction.rename,
                    child: Text(l.renameGroup),
                  ),
                  PopupMenuItem(
                    value: _GroupAction.update,
                    enabled: canSaveGroup,
                    child: Text(l.updateGroup),
                  ),
                  PopupMenuItem(
                    value: _GroupAction.remove,
                    child: Text(l.delete),
                  ),
                ],
              ),
            ),
          if (canSaveGroup)
            TextButton.icon(
              onPressed: () => _editGroup(null, _GroupAction.rename),
              icon: const Icon(Icons.add),
              label: Text(l.saveGroup),
            ),
        ]),
      ],
      if (s.busy) const LinearProgressIndicator(),
    ];
  }

  Future<void> _openSavedGroup(String name) async {
    final connected = await s.openGroup(name);
    if (c.mounted && !connected) {
      ScaffoldMessenger.of(c)
          .showSnackBar(SnackBar(content: Text(l.groupConnectionIncomplete)));
    }
  }

  Future<void> _editGroup(String? name, _GroupAction action) async {
    switch (action) {
      case _GroupAction.rename:
        final value = await ask(
          l.groupName,
          name ?? '',
          valid: (v) => s.availableGroupName(v, current: name),
        );
        if (value == null || !c.mounted) return;
        if (name == null) {
          s.saveGroup(value);
        } else {
          s.renameGroup(name, value);
        }
      case _GroupAction.update:
        if (name != null) s.saveGroup(name, replace: true);
      case _GroupAction.remove:
        if (name != null &&
            await confirm('${l.delete} • $name?') &&
            c.mounted) {
          s.removeGroup(name);
        }
    }
  }

  Future<void> field(Profile p, bool service) async {
    final v = await ask(
      service ? l.service : l.charId,
      service ? p.service : p.characteristic,
      valid: (v) =>
          v.isEmpty ||
          RegExp(
            r'^([0-9a-fA-F]{4}|[0-9a-fA-F]{8}|[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})$',
          ).hasMatch(v),
    );
    if (v == null) return;
    if (service) {
      p.service = v;
    } else {
      p.characteristic = v;
    }
    s.changed();
  }

  List<Widget> devices() => [
    ...groupControls(),
    if (s.devices.isNotEmpty) heading(l.savedDevices),
    for (final p in s.devices)
      Padding(
        key: ValueKey(p.id),
        padding: const EdgeInsets.only(bottom: 8),
        child: _Surface(
          child: ListTile(
            onTap: () => openStrip(p),
            leading: _IconTile(
              s.online(p) ? Icons.bluetooth_connected : Icons.light_outlined,
              active: s.online(p),
            ),
            title: Text(p.name),
            subtitle: Text(s.online(p) ? l.connected : l.idle),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                connection(p),
                IconButton(
                  tooltip: l.stripSettings,
                  onPressed: () => openStrip(p),
                  icon: const Icon(Icons.tune),
                ),
              ],
            ),
          ),
        ),
      ),
    _Surface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _IconTile(Icons.bluetooth_searching_rounded),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.searchTitle,
                      style: Theme.of(c).textTheme.titleMedium,
                    ),
                    Text(status, style: Theme.of(c).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          toggle(l.filter, s.filter, (v) => s.filter = v),
          FilledButton.icon(
            onPressed: s.scanner.scanning || s.busy ? null : s.scanner.scan,
            icon: const Icon(Icons.radar),
            label: Text(l.scan),
          ),
          if (s.scanner.scanning) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    ),
    for (final link in s.links.values)
      if (link.transport.error.isNotEmpty) Text(link.transport.error),
    if (s.scanner.error.isNotEmpty)
      SelectableText('$status • ${s.scanner.error}'),
    for (final entry in s.scanner.found.entries)
      if (!s.devices.any((p) => p.id == entry.key) &&
          (!s.filter ||
              BleLamp.byName(entry.value.$1) != null ||
              RegExp(
                'led|rgb|dmx|light|strip|melk',
                caseSensitive: false,
              ).hasMatch(entry.value.$1)))
        ListTile(
          title: Text(entry.value.$1.isEmpty ? l.unknown : entry.value.$1),
          subtitle: Text(
            s.developer
                ? '${entry.key}\n${entry.value.$2} dBm'
                : '${entry.value.$2} dBm',
          ),
          trailing: connection(
            s.devices.where((p) => p.id == entry.key).firstOrNull ??
                Profile(
                  entry.key,
                  entry.value.$1.isEmpty ? l.unknown : entry.value.$1,
                ),
          ),
        ),
  ];
  Future<void> manual(Endpoint e, bool fast) async {
    final raw = await ask(
      'HEX',
      '',
      valid: (x) =>
          RegExp(r'^([0-9A-Fa-f]{2})+$').hasMatch(x.replaceAll(' ', '')),
    );
    if (raw == null || !c.mounted) return;
    final bytes = RegExp('[0-9A-Fa-f]{2}')
        .allMatches(raw.replaceAll(' ', ''))
        .map((m) => int.parse(m[0]!, radix: 16))
        .toList();
    if (await confirm(
      '${l.send}?\n${b.active?.name}\n${e.service} / ${e.id} · ${fast ? 'WNR' : 'W'}\n${hex(bytes)}',
    )) {
      await b.guard(() => b.send(e, bytes, fast));
    }
  }

  List<Widget> inspector() {
    if (!s.developer) return [];
    final log = b.log.join('\n');
    return [
      Text('${b.active?.name ?? ''} • $status'),
      if (b.error.isNotEmpty) Text(b.error),
      if (b.active != null)
        for (final service in b.services) ...[
          heading(service),
          for (final e in b.ports.where((e) => e.service == service))
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText('${e.id}\n${e.flags}'),
                Wrap(
                  children: [
                    if (e.read)
                      IconButton(
                        onPressed: () => b.read(e),
                        icon: const Icon(Icons.download),
                      ),
                    if (e.notify)
                      IconButton(
                        onPressed: () => b.toggle(e),
                        icon: Icon(
                          b.listening.containsKey(e)
                              ? Icons.notifications_active
                              : Icons.notifications_none,
                        ),
                      ),
                    if (e.write)
                      TextButton(
                        onPressed: () => manual(e, false),
                        child: const Text('HEX → W'),
                      ),
                    if (e.fast)
                      TextButton(
                        onPressed: () => manual(e, true),
                        child: const Text('HEX → WNR'),
                      ),
                  ],
                ),
              ],
            ),
        ],
      ListTile(
        title: Text(l.logs),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: log)),
              icon: const Icon(Icons.copy),
            ),
            IconButton(
              onPressed: () => b.guard(() async {
                final box = c.findRenderObject()! as RenderBox;
                await SharePlus.instance.share(
                  ShareParams(
                    text: log,
                    sharePositionOrigin:
                        box.localToGlobal(Offset.zero) & box.size,
                  ),
                );
              }),
              icon: const Icon(Icons.share),
            ),
          ],
        ),
      ),
      SelectableText(
        log,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
      ),
    ];
  }
}
