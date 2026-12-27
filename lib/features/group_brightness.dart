part of '../app/app.dart';

class _GroupBrightnessControl extends StatefulWidget {
  const _GroupBrightnessControl({
    required this.studio,
    required this.strips,
    required this.child,
  });

  final Studio studio;
  final List<Profile> strips;
  final Widget child;

  @override
  State<_GroupBrightnessControl> createState() =>
      _GroupBrightnessControlState();
}

class _GroupBrightnessControlState extends State<_GroupBrightnessControl> {
  static const _stripStep = 45.0;
  static const _pixelsPerPercent = 2.0;
  static const _axisThreshold = 6.0;
  static const _accessibilityStep = 5;

  bool _expanded = false;
  int _index = 0;
  int? _pointer;
  Offset _previousPosition = Offset.zero;
  Offset _directionChange = Offset.zero;
  Axis? _axis;
  double _verticalTravel = 0;
  double _percent = 0;

  Profile get _strip => widget.strips[_index];

  @override
  void didUpdateWidget(_GroupBrightnessControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.strips[_index];
    final index = widget.strips.indexWhere((strip) => strip.id == previous.id);
    _index = index < 0 ? 0 : index;
    if (index < 0) _resetDrag();
  }

  void _resetDrag() {
    _axis = null;
    _directionChange = Offset.zero;
    _verticalTravel = 0;
    _percent = _strip.groupBrightness.toDouble();
  }

  void _start(LongPressStartDetails details) {
    setState(() {
      _expanded = true;
      _previousPosition = details.globalPosition;
      _resetDrag();
    });
    widget.studio.tap();
  }

  void _stopTracking(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    if (_expanded) setState(() => _expanded = false);
  }

  void _move(LongPressMoveUpdateDetails details) {
    if (!_expanded) return;
    var delta = details.globalPosition - _previousPosition;
    _previousPosition = details.globalPosition;
    setState(() {
      final direction = delta.dx.abs() > delta.dy.abs()
          ? Axis.horizontal
          : Axis.vertical;
      if (_axis != direction) {
        _directionChange += delta;
        final distance = direction == Axis.horizontal
            ? _directionChange.dx
            : _directionChange.dy;
        if (distance.abs() < _axisThreshold) return;
        _axis = direction;
        delta = _directionChange;
        _verticalTravel = 0;
      }
      _directionChange = Offset.zero;
      if (direction == Axis.horizontal) {
        _percent = (_percent + delta.dx / _pixelsPerPercent).clamp(
          0,
          Profile.maxGroupBrightness.toDouble(),
        );
        widget.studio.setGroupBrightness(_strip, _percent.round());
      } else {
        _verticalTravel += delta.dy;
        final steps = (_verticalTravel / _stripStep).truncate();
        if (steps == 0) return;
        _verticalTravel -= steps * _stripStep;
        _select(_index - steps);
      }
    });
  }

  void _select(int index) {
    final next = index.clamp(0, widget.strips.length - 1);
    if (_index == next) return;
    _index = next;
    _percent = _strip.groupBrightness.toDouble();
    widget.studio.tap();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final percent = _strip.groupBrightness;
    final increase = min(
      Profile.maxGroupBrightness,
      percent + _accessibilityStep,
    );
    final decrease = max(0, percent - _accessibilityStep);
    return Semantics(
      hint: l.groupBrightnessGestures,
      value: '${_strip.name}, $percent%',
      increasedValue: increase > percent ? '${_strip.name}, $increase%' : null,
      decreasedValue: decrease < percent ? '${_strip.name}, $decrease%' : null,
      onIncrease: increase > percent
          ? () => widget.studio.setGroupBrightness(_strip, increase)
          : null,
      onDecrease: decrease < percent
          ? () => widget.studio.setGroupBrightness(_strip, decrease)
          : null,
      customSemanticsActions: {
        if (_index > 0)
          CustomSemanticsAction(label: l.previous): () =>
              setState(() => _select(_index - 1)),
        if (_index < widget.strips.length - 1)
          CustomSemanticsAction(label: l.nextMode): () =>
              setState(() => _select(_index + 1)),
      },
      child: Listener(
        onPointerDown: (event) {
          if (event.buttons == kPrimaryButton) _pointer ??= event.pointer;
        },
        onPointerUp: _stopTracking,
        onPointerCancel: _stopTracking,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onLongPressStart: _start,
          onLongPressMoveUpdate: _move,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              widget.child,
              if (_expanded)
                IgnorePointer(
                  child: ExcludeSemantics(
                    child: _GroupBrightnessList(
                      key: const ValueKey('strip-brightness-list'),
                      studio: widget.studio,
                      strips: widget.strips,
                      selectedIndex: _index,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupBrightnessList extends StatelessWidget {
  const _GroupBrightnessList({
    super.key,
    required this.studio,
    required this.strips,
    required this.selectedIndex,
  });

  final Studio studio;
  final List<Profile> strips;
  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l = AppLocalizations.of(context)!;
    final rowHeight = MediaQuery.textScalerOf(context).scale(23) + 27;
    final visible = min(
      5,
      max(2, ((MediaQuery.sizeOf(context).height - 240) / rowHeight).floor()),
    );
    final start = max(
      0,
      min(selectedIndex - visible ~/ 2, strips.length - visible),
    );
    final end = min(start + visible, strips.length);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l.groupBrightnessTitle,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const Icon(Icons.unfold_more_rounded, size: 15),
                  if (strips.length > visible)
                    Text(
                      '${selectedIndex + 1}/${strips.length}',
                      style: theme.textTheme.labelSmall,
                    ),
                ],
              ),
            ),
            for (var index = start; index < end; index++)
              _GroupBrightnessRow(
                key: ValueKey(strips[index].id),
                strip: strips[index],
                selected: index == selectedIndex,
                output: studio.outputBrightness(strips[index]),
              ),
          ],
        ),
      ),
    );
  }
}

class _GroupBrightnessRow extends StatelessWidget {
  const _GroupBrightnessRow({
    super.key,
    required this.strip,
    required this.selected,
    required this.output,
  });

  final Profile strip;
  final bool selected;
  final int output;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l = AppLocalizations.of(context)!;
    final percent = strip.groupBrightness;
    final ink = selected ? scheme.onSurface : scheme.onSurfaceVariant;

    return Semantics(
      selected: selected,
      child: Container(
        margin: const EdgeInsets.only(top: 3),
        decoration: BoxDecoration(
          color: selected ? scheme.surfaceContainerHigh : Colors.transparent,
          border: Border.all(
            color: selected ? scheme.outline : scheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.fromLTRB(9, 6, 9, 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    strip.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(color: ink),
                  ),
                ),
                const SizedBox(width: 8),
                if (selected) ...[
                  Icon(Icons.swap_horiz_rounded, size: 15, color: ink),
                  const SizedBox(width: 4),
                ],
                Text(
                  '$percent%',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: percent / Profile.maxGroupBrightness,
              minHeight: 3,
              borderRadius: BorderRadius.circular(2),
              color: ink,
              backgroundColor: scheme.outlineVariant,
            ),
            const SizedBox(height: 3),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                l.effectiveStripBrightness(output),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
