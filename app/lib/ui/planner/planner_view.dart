// Port of Sources/Grove/Planner/PlannerView.swift: the time grid with its
// header. `PlannerKind.week` is the Planner screen. `PlannerKind.today` is
// the timeline of one day: a small header and no day names.
// `PlannerKind.month` is the Calendar screen: the same header over the grid
// of the month.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:grove/core/model/day_key.dart';
import 'package:grove/core/model/event.dart';
import 'package:grove/core/planner/planner_math.dart';
import 'package:grove/state/state.dart' hide MotionRules;

import '../calendar/day_menu.dart';
import '../calendar/month_view.dart';
import '../shell/shell_layout.dart';
import '../theme/grove_theme.dart';
import '../theme/named_colors.dart';
import '../theme/panel.dart';
import '../theme/symbols.dart';
import 'block_subtask_editor.dart';
import 'day_columns.dart';
import 'day_marker_buttons.dart';
import 'planner_dialogs.dart';
import 'planner_geometry.dart';
import 'planner_grid.dart';
import 'planner_kind.dart';
import 'replan_dialog.dart';
import 'sticky_strip.dart';
import 'weather_label.dart';
import 'workload.dart';

class PlannerView extends StatefulWidget {
  const PlannerView({
    super.key,
    required this.store,
    required this.kind,
    this.day,
  });

  /// The setting of the mood colours of the month.
  static const moodTintKey = 'calendar.moodTint';

  final AppStore store;
  final PlannerKind kind;

  /// The day of the one-day timeline (`PlannerKind.today`). Null is today.
  /// The Today screen gives tomorrow when it shows tomorrow.
  final DayKey? day;

  @override
  State<PlannerView> createState() => _PlannerViewState();
}

class _PlannerViewState extends State<PlannerView> {
  bool _dropToStrip = false;
  final _grid = GlobalKey<PlannerGridState>();
  int _scrollRequest = 0;
  int _todaySeen = 0;

  /// One window at a time: the plan, the warning, the question or the
  /// subtasks of a goal block.
  bool _windowOpen = false;

  AppStore get _store => widget.store;
  PlannerKind get _kind => widget.kind;

  int get _workStart => _store.prefs.getInt('planner.workStart') ?? 9 * 60;
  int get _workEnd => _store.prefs.getInt('planner.workEnd') ?? 18 * 60;

  @override
  void initState() {
    super.initState();
    _todaySeen = _store.todayRequest;
    _store.addListener(_storeChanged);
    // The palette may ask for "Plan my day" while this screen is not shown.
    // The request waits for it here.
    WidgetsBinding.instance.addPostFrameCallback((_) => _openWindows());
  }

  @override
  void didUpdateWidget(PlannerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      oldWidget.store.removeListener(_storeChanged);
      widget.store.addListener(_storeChanged);
      _todaySeen = widget.store.todayRequest;
    }
  }

  @override
  void dispose() {
    _store.removeListener(_storeChanged);
    super.dispose();
  }

  void _storeChanged() {
    if (!mounted) return;
    if (_store.todayRequest != _todaySeen) {
      _todaySeen = _store.todayRequest;
      _scrollRequest += 1;
    }
    // A change can come in the middle of a frame. The work waits for its end.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _storeChanged());
      return;
    }
    setState(() {});
    _openWindows();
  }

  /// Shows what the store asks for: the plan, the warning or the question.
  void _openWindows() {
    if (!mounted || _windowOpen) return;
    final prompt = _store.recurringPrompt;
    final warning = _store.overloadWarning;
    if (prompt != null) {
      unawaited(_askScope(prompt));
    } else if (warning != null) {
      unawaited(_warn(warning));
    } else if (_store.planMyDayHandled != _store.planMyDayRequest) {
      _store.planMyDayHandled = _store.planMyDayRequest;
      unawaited(_showPlan());
    } else if (_store.editingBlockSubtasks case final blockId?) {
      unawaited(_editSubtasks(blockId));
    }
  }

  /// The subtasks of a goal block ("Subtasks…" in the menu of the block).
  Future<void> _editSubtasks(String blockId) async {
    _windowOpen = true;
    await showBlockSubtaskEditor(context, _store, blockId);
    _windowOpen = false;
    if (_store.editingBlockSubtasks == blockId) _store.closeBlockSubtasks();
    _openWindows();
  }

  Future<void> _askScope(RecurringPrompt prompt) async {
    _windowOpen = true;
    final scope = await showRecurringQuestion(context, prompt.verb);
    _windowOpen = false;
    if (scope != null) {
      _store.answerRecurring(scope, prompt: prompt);
    } else if (_store.recurringPrompt?.id == prompt.id) {
      _store.cancelRecurring();
    }
    _openWindows();
  }

  Future<void> _warn(String message) async {
    _windowOpen = true;
    await showBusyDay(context, message);
    _windowOpen = false;
    _store.overloadWarning = null;
    _openWindows();
  }

  Future<void> _showPlan() async {
    final day = _store.selectedDay;
    final plan = _store.planMyDayPreview(
      day: day,
      workStart: _workStart,
      workEnd: _workEnd,
      step: PlannerMath.step,
    );
    if (plan.isEmpty) {
      _store.showToast(
        'Nothing to plan. No unscheduled task fits in working hours.',
      );
      return;
    }
    _windowOpen = true;
    final apply = await showPlanSheet(context, plan);
    _windowOpen = false;
    if (apply) _store.applyPlan(plan, day: day);
    _openWindows();
  }

  /// "Reorganise rest of day": the open tasks and goal blocks of today go
  /// after now, each with how much of it is done.
  Future<void> _showReplan() async {
    if (_windowOpen) return;
    final input = _store.replanInput();
    if (input.from >= PlannerMath.dayEnd) {
      _store.showToast('Nothing left of today to plan.');
      return;
    }
    if (input.items.isEmpty) {
      _store.showToast('Nothing to reorganise.');
      return;
    }
    _windowOpen = true;
    final pct = await showReplanSheet(context, input);
    _windowOpen = false;
    // Plan from the same minute as the sheet, so Apply does what it showed.
    if (pct != null) _store.applyReplan(pct, now: input.now);
    _openWindows();
  }

  /// Whose tasks "Plan my day" plans, for its tooltip: the day in view.
  String get _planDayWord =>
      switch (_store.clockToday.daysUntil(_store.selectedDay)) {
        0 => "today's",
        1 => "tomorrow's",
        _ => "the chosen day's",
      };

  // Days

  /// A narrow screen shows one day column in place of the week.
  bool _oneDay(BuildContext context) =>
      _kind == PlannerKind.week &&
      ShellRules.layoutFor(MediaQuery.sizeOf(context).width) ==
          ShellLayout.phone;

  List<DayKey> _days(BuildContext context) => _oneDay(context)
      ? [_store.selectedDay]
      : _kind.days(
          selected: _store.selectedDay,
          today: widget.day ?? _store.clockToday,
          sundayFirst: _store.weekStartsSunday,
        );

  void _move(BuildContext context, int direction) {
    _store.selectedDay = _oneDay(context)
        ? _store.selectedDay.adding(days: direction)
        : _kind.moved(_store.selectedDay, by: direction);
  }

  void _goToday() {
    _store.selectedDay = _store.clockToday;
    setState(() => _scrollRequest += 1);
  }

  String _title(BuildContext context, List<DayKey> days) {
    if (_kind == PlannerKind.today) return 'Timeline';
    if (_kind == PlannerKind.month) {
      final day = _store.selectedDay;
      return '${NotesRules.months[day.month - 1]} ${day.year}';
    }
    if (days.length == 1) return NotesRules.longDay(days.first);
    return '${NotesRules.shortDate(days.first)} – '
        '${NotesRules.shortDate(days.last)} ${days.last.year}';
  }

  // Build

  // The timer of a focus session is not here: the window hosts it over
  // each screen (`FocusLayer` in `StoreApp`).
  @override
  Widget build(BuildContext context) {
    final theme = GroveTheme.of(context);
    final days = _days(context);
    final phone =
        ShellRules.layoutFor(MediaQuery.sizeOf(context).width) ==
        ShellLayout.phone;
    final pad = phone ? 12.0 : 16.0;
    final corners = BorderRadius.circular(theme.radius);
    if (_kind == PlannerKind.month) {
      return Padding(
        padding: EdgeInsets.fromLTRB(pad, 6, pad, pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            _header(context, theme, days),
            Expanded(
              child: Panel(
                child: ClipRRect(
                  borderRadius: corners,
                  child: MonthView(
                    store: _store,
                    moodTint: _moodTint,
                    // A click on a day opens the Planner on that week.
                    openDay: (day) => _store
                      ..selectedDay = day
                      ..screen = Screen.planner,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final events = _store.allDayEvents(DayRange(days.first, days.last));
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (_kind == PlannerKind.today)
          _columnHeader(context, theme)
        else
          _header(context, theme, days),
        if (events.isNotEmpty) _allDayStrip(theme, events),
        Expanded(
          child: Panel(
            child: ClipRRect(
              borderRadius: corners,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_kind == PlannerKind.week) _dayHeaders(theme, days),
                  StickyStrip(
                    store: _store,
                    days: days,
                    isDropTarget: _dropToStrip,
                    workStart: _workStart,
                    workEnd: _workEnd,
                    // The block of "Fit" grows in.
                    aroundFit: (fit) {
                      final grid = _grid.currentState;
                      grid == null ? fit() : grid.growNew(fit);
                    },
                  ),
                  Expanded(
                    child: PlannerGrid(
                      key: _grid,
                      store: _store,
                      days: days,
                      hourHeight: _store.plannerHourHeight,
                      workStart: _workStart,
                      workEnd: _workEnd,
                      scrollRequest: _scrollRequest,
                      onStripTarget: (value) {
                        if (value != _dropToStrip) {
                          setState(() => _dropToStrip = value);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
    if (_kind == PlannerKind.today) return content;
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 6, pad, pad),
      child: content,
    );
  }

  // Header

  ({int planned, int free, int done, int total}) get _totals {
    final day = _store.selectedDay;
    return _store.dayTotals(
      day,
      blocks: _store.blocks(DayRange.single(day)),
      workStart: _workStart,
      workEnd: _workEnd,
    );
  }

  bool get _moodTint => _store.prefs.getBool(PlannerView.moodTintKey) ?? false;

  /// The numbers of the month: its events and its open tasks.
  String get _monthStats {
    final grid = _kind.days(
      selected: _store.selectedDay,
      today: _store.clockToday,
      sundayFirst: _store.weekStartsSunday,
    );
    final info = _store.dayInfo(DayRange(grid.first, grid.last));
    final month = _store.selectedDay.month;
    final events = <String>{};
    var tasks = 0;
    for (final day in grid) {
      if (day.month != month) continue;
      events.addAll([
        for (final e in info[day]?.events ?? const <EventItem>[]) e.id,
      ]);
      tasks += info[day]?.openTasks ?? 0;
    }
    return '${events.length} event${events.length == 1 ? '' : 's'} · '
        '$tasks open task${tasks == 1 ? '' : 's'}';
  }

  /// Under the title: the workload bar for a day, the numbers of the month
  /// for the month.
  Widget _stats() {
    if (_kind == PlannerKind.month) {
      final theme = GroveTheme.of(context);
      return Text(
        _monthStats,
        key: const ValueKey('month-stats'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.body(11).copyWith(color: theme.muted),
      );
    }
    final t = _totals;
    return WorkloadBar(
      planned: t.planned,
      limit: _store.dailyLimitMinutes,
      detail:
          '${PlannerMath.duration(t.planned)} planned · '
          '${PlannerMath.duration(t.free)} free in working hours · '
          '${t.done}/${t.total} done',
    );
  }

  /// One row when there is room. Two or three rows when there is not.
  Widget _header(BuildContext context, GroveTheme theme, List<DayKey> days) {
    final day = _store.selectedDay;
    final nav = <Widget>[
      _HeaderButton(
        label: 'Previous',
        tooltip: 'Previous',
        icon: Icons.chevron_left,
        onTap: () => _move(context, -1),
      ),
      _HeaderButton(
        key: const ValueKey('planner-today'),
        label: 'Today',
        text: 'Today',
        onTap: _goToday,
      ),
      _HeaderButton(
        label: 'Next',
        tooltip: 'Next',
        icon: Icons.chevron_right,
        onTap: () => _move(context, 1),
      ),
      _HeaderButton(
        label: 'Note for the day',
        tooltip: day == _store.clockToday
            ? "Today's note"
            : 'Note for ${NotesRules.weekdayName(day)} '
                  '${NotesRules.shortDate(day)}',
        icon: symbolIcon('note.text'),
        onTap: () => _store.openDailyNote(day),
      ),
    ];
    final title = ThemedHeading(_title(context, days), 22);
    return LayoutBuilder(
      builder: (context, box) {
        final stats = SizedBox(width: 220, child: _stats());
        // One row from this width on: the dates of the week are whole.
        if (box.maxWidth >= 680) {
          return Row(
            spacing: 10,
            children: [
              ...nav,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [title, stats],
                ),
              ),
              _planButton(compact: false),
              ..._zoomButtons(),
            ],
          );
        }
        final first = Row(
          spacing: 10,
          children: [
            ...nav,
            Expanded(child: title),
          ],
        );
        // The words "Plan my day" and the zoom need this much room next to
        // the numbers.
        if (box.maxWidth >= 470) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              first,
              Row(
                spacing: 10,
                children: [
                  stats,
                  const Spacer(),
                  _planButton(compact: false),
                  ..._zoomButtons(),
                ],
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            first,
            Row(
              spacing: 10,
              children: [
                Expanded(child: _stats()),
                _planButton(compact: true),
                ..._zoomButtons(),
              ],
            ),
          ],
        );
      },
    );
  }

  /// The small header of the one-day timeline: a title, the day's numbers,
  /// "Reorganise rest of day" on today or "Plan my day" on another day, and
  /// the zoom.
  Widget _columnHeader(BuildContext context, GroveTheme theme) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      Row(
        spacing: 8,
        children: [
          const Expanded(child: ThemedHeading('Timeline', 20)),
          if ((widget.day ?? _store.clockToday) == _store.clockToday)
            _HeaderButton(
              key: const ValueKey('replan-day'),
              label: 'Reorganise rest of day',
              tooltip: 'Reorganise rest of day',
              icon: symbolIcon('arrow.triangle.2.circlepath'),
              small: true,
              onTap: _showReplan,
            )
          else
            _planButton(compact: true, small: true),
          ..._zoomButtons(small: true),
        ],
      ),
      _stats(),
    ],
  );

  Widget _planButton({required bool compact, bool small = false}) =>
      _kind == PlannerKind.month
      ? _HeaderButton(
          key: const ValueKey('mood-tint'),
          label: 'Tint days by mood',
          tooltip: 'Tint each day by the mood of its note',
          icon: symbolIcon('face.smiling'),
          active: _moodTint,
          onTap: () {
            _store.prefs.set(PlannerView.moodTintKey, !_moodTint);
            setState(() {});
          },
        )
      : compact
      ? _HeaderButton(
          key: const ValueKey('plan-my-day'),
          label: 'Plan my day',
          tooltip:
              'Plan my day: fit $_planDayWord unscheduled tasks into free '
              'working hours',
          icon: symbolIcon('wand.and.stars'),
          small: small,
          onTap: _showPlan,
        )
      : _HeaderButton(
          key: const ValueKey('plan-my-day'),
          label: 'Plan my day',
          tooltip:
              'Fit $_planDayWord unscheduled tasks into free working hours',
          text: 'Plan my day',
          onTap: _showPlan,
        );

  List<Widget> _zoomButtons({bool small = false}) => [
    if (_kind != PlannerKind.month) ...[
      _HeaderButton(
        label: 'Zoom out',
        tooltip: 'Zoom out',
        icon: Icons.zoom_out,
        small: small,
        onTap: () => _store.zoomPlanner(1 / 1.2),
      ),
      _HeaderButton(
        label: 'Zoom in',
        tooltip: 'Zoom in',
        icon: Icons.zoom_in,
        small: small,
        onTap: () => _store.zoomPlanner(1.2),
      ),
    ],
  ];

  /// The day menu of a day name. [at] is null for a screen reader: the menu
  /// opens at the name.
  void _dayMenu(BuildContext context, DayKey day, Offset? at) {
    final box = context.findRenderObject() as RenderBox?;
    final where = at ?? box?.localToGlobal(Offset.zero) ?? Offset.zero;
    showDayMenu(
      context,
      where,
      store: _store,
      day: day,
      planDay: () {
        _store.selectedDay = day;
        _showPlan();
      },
      // A new wake-up or sleep line can be above or below the hours on the
      // screen.
      onMarkerAdded: (minute) =>
          _grid.currentState?.scrollToMinute(minute, animated: true),
    );
  }

  Widget _dayHeaders(GroveTheme theme, List<DayKey> days) {
    final today = _store.clockToday;
    // Each date gets a weather line when one day of the week has weather,
    // so the dates stay in one row.
    final weather = days.any((d) => _store.weatherFor(d) != null);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.line)),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            const SizedBox(width: PlannerGeometry.gutterWidth),
            ...dayColumns(box.maxWidth - PlannerGeometry.gutterWidth, [
              for (final day in days)
                _dayHeader(theme, day, isToday: day == today, weather: weather),
            ]),
          ],
        ),
      ),
    );
  }

  /// The name of one day, and its sun and moon: at the sides of the name, or
  /// under it in a narrow column.
  Widget _dayHeader(
    GroveTheme theme,
    DayKey day, {
    required bool isToday,
    required bool weather,
  }) => LayoutBuilder(
    builder: (context, box) {
      final name = Semantics(
        container: true,
        excludeSemantics: true,
        button: true,
        label: NotesRules.longDay(day),
        onTap: () => _store.selectedDay = day,
        onLongPress: () => _dayMenu(context, day, null),
        child: GestureDetector(
          key: ValueKey('day-header-${day.string}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _store.selectedDay = day,
          onSecondaryTapUp: (d) => _dayMenu(context, day, d.globalPosition),
          onLongPressStart: (d) => _dayMenu(context, day, d.globalPosition),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  NotesRules.weekdayName(day).substring(0, 3),
                  maxLines: 1,
                  style: theme
                      .body(11)
                      .copyWith(color: isToday ? theme.accent : theme.ink),
                ),
                Text(
                  '${day.day}',
                  maxLines: 1,
                  style: theme
                      .body(15, weight: FontWeight.w700)
                      .copyWith(color: isToday ? theme.accent : theme.ink),
                ),
                if (weather)
                  SizedBox(
                    height: 15,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: WeatherLabel(store: _store, day: day),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      final gap = MediaQuery.textScalerOf(context).scale(40).ceilToDouble();
      // A wide column is the one of a phone: room for a finger.
      final side = box.maxWidth >= 200 ? 44.0 : 28.0;
      final beside = box.maxWidth >= side * 2 + gap;
      Widget button(DayMarkerKind kind) => DayMarkerButton(
        store: _store,
        kind: kind,
        day: day,
        width: beside ? side : min(side, box.maxWidth / 2).floorToDouble(),
        height: beside ? 37 : 26,
        onSet: (minute) =>
            _grid.currentState?.scrollToMinute(minute, animated: true),
      );
      final wake = button(DayMarkerKind.wake);
      final sleep = button(DayMarkerKind.sleep);
      if (!beside) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            name,
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [wake, sleep],
            ),
          ],
        );
      }
      return Stack(
        children: [
          SizedBox(width: box.maxWidth, child: name),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                wake,
                SizedBox(width: gap),
                sleep,
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _allDayStrip(GroveTheme theme, List<EventItem> events) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 6,
          children: [
            Text('All day', style: theme.body(11).copyWith(color: theme.muted)),
            for (final e in events)
              GestureDetector(
                key: ValueKey('all-day-${e.id}'),
                onTap: () => _store.editEvent(e),
                child: ThemedChip(
                  tint: theme.color(e.color),
                  fill: 0.2,
                  child: Text(
                    e.title,
                    maxLines: 1,
                    style: theme
                        .body(11, weight: FontWeight.w600)
                        .copyWith(color: theme.ink),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// A bordered button of the planner header: a picture or a word.
class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    super.key,
    required this.label,
    required this.onTap,
    this.tooltip,
    this.icon,
    this.text,
    this.small = false,
    this.active,
  }) : assert(icon != null || text != null, 'A picture or a word.');

  /// The name a screen reader says.
  final String label;
  final VoidCallback onTap;
  final String? tooltip;
  final IconData? icon;
  final String? text;
  final bool small;

  /// A switch that is on or off. null is a plain button.
  final bool? active;

  @override
  Widget build(BuildContext context) {
    final theme = GroveTheme.of(context);
    final icon = this.icon;
    final on = active ?? false;
    final height = small ? 24.0 : 28.0;
    Widget button = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: on
                ? Color.alphaBlend(
                    theme.accent.withValues(alpha: 0.22),
                    theme.surface2,
                  )
                : theme.surface2,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: on ? theme.accent : theme.line),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: height, minHeight: height),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: icon == null ? 10 : 5),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: icon != null
                    ? Icon(
                        icon,
                        size: small ? 14 : 16,
                        color: on ? theme.accent : theme.ink,
                      )
                    : Text(
                        text!,
                        maxLines: 1,
                        style: theme.body(13).copyWith(color: theme.ink),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
    final tooltip = this.tooltip;
    if (tooltip != null) {
      button = Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: button,
      );
    }
    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      toggled: active,
      label: label,
      tooltip: tooltip,
      onTap: onTap,
      child: button,
    );
  }
}
