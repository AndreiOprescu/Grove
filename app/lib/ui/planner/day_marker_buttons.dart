// The sun and the moon next to a date: one press opens the times to choose
// from. The sun is the wake-up line of the day, the moon is its sleep line.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:grove/core/model/day_key.dart';
import 'package:grove/core/planner/planner_math.dart';
import 'package:grove/state/state.dart' hide MotionRules;

import '../tasks/task_widgets.dart';
import '../theme/grove_theme.dart';
import '../theme/symbols.dart';

/// Opens the times of one line of [day] at [global]. [onSet] gets the minute
/// that was chosen.
Future<void> showDayMarkerMenu(
  BuildContext context,
  Offset global, {
  required AppStore store,
  required DayMarkerKind kind,
  required DayKey day,
  ValueChanged<int>? onSet,
}) {
  final now = store.dayMarker(kind, day);
  return showGroveMenu(context, global, [
    MenuLine.title(
      '${kind.label} · ${NotesRules.weekdayName(day).substring(0, 3)} '
      '${NotesRules.shortDate(day)}',
    ),
    for (final minute in DayMarkerRules.choices(kind))
      MenuLine(PlannerMath.clock(minute), () {
        store.setDayMarker(kind, day, minute);
        onSet?.call(minute);
      }, checked: minute == now),
    if (now != null) ...[
      const MenuLine.divider(),
      MenuLine(
        'Remove ${kind.lineName}',
        () => store.removeDayMarker(kind, day),
      ),
    ],
  ]);
}

/// The sun or the moon of one day. It has the color of the lines when the
/// day has the line, and is quiet when it has not.
class DayMarkerButton extends StatelessWidget {
  const DayMarkerButton({
    super.key,
    required this.store,
    required this.kind,
    required this.day,
    this.width = 32,
    this.height = 32,
    this.iconSize = 15,
    this.onSet,
  });

  final AppStore store;
  final DayMarkerKind kind;
  final DayKey day;

  /// The part that takes the pointer.
  final double width;
  final double height;
  final double iconSize;
  final ValueChanged<int>? onSet;

  @override
  Widget build(BuildContext context) {
    final theme = GroveTheme.of(context);
    final minute = store.dayMarker(kind, day);
    final tip = minute == null
        ? switch (kind) {
            DayMarkerKind.wake => 'Set wake-up time',
            DayMarkerKind.sleep => 'Set sleep time',
          }
        : '${kind.label} ${PlannerMath.clock(minute)}';
    void open() {
      final box = context.findRenderObject()! as RenderBox;
      unawaited(
        showDayMarkerMenu(
          context,
          box.localToGlobal(Offset(0, box.size.height)),
          store: store,
          kind: kind,
          day: day,
          onSet: onSet,
        ),
      );
    }

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      label: '$tip, ${NotesRules.longDay(day)}',
      onTap: open,
      child: Tooltip(
        message: tip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: ValueKey('day-marker-button-${kind.name}-${day.string}'),
            behavior: HitTestBehavior.opaque,
            onTap: open,
            child: SizedBox(
              width: width,
              height: height,
              child: Center(
                child: Icon(
                  symbolIcon(kind.symbol),
                  size: iconSize,
                  color: minute == null ? theme.muted : theme.accent3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
