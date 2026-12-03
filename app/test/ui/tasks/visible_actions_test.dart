// The actions that were only in a right-click menu have a button, the check
// box is easy to press, and a delete has an Undo button.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../planner/planner_support.dart';

Finder key(String name) => find.byKey(ValueKey(name));

Finder line(String text) => find.descendant(
  of: find.byType(PopupMenuItem<VoidCallback>),
  matching: find.text(text),
);

Future<(AppStore, String)> open(WidgetTester tester, {Size? size}) async {
  final store = plannerStore()
    ..screen = Screen.planner
    ..leftPane = LeftPane.tasks;
  final id = store.quickAdd('Read', placement: TaskPlacement.inbox)!.id;
  await pumpPlanner(tester, store, size: size ?? desktopSize);
  return (store, id);
}

void main() {
  for (final size in [desktopSize, phoneSize]) {
    testWidgets('the "…" of a task opens its menu: $size', (tester) async {
      final (store, id) = await open(tester, size: size);
      await tester.tap(key('task-more-$id'));
      await tester.pumpAndSettle();
      expect(line('Tomorrow'), findsOneWidget);
      expect(line('High'), findsOneWidget);
      await tester.tap(line('High'));
      await tester.pumpAndSettle();
      expect(store.repos.tasks.get(id)!.priority, 3);
      expect(store.selectedTaskId, isNull);
    });

    testWidgets('the check box takes a press next to it: $size', (
      tester,
    ) async {
      final (store, id) = await open(tester, size: size);
      final area = tester.getRect(key('check-$id'));
      expect(area.width, greaterThanOrEqualTo(36));
      expect(area.height, greaterThanOrEqualTo(36));
      await tester.tapAt(area.topLeft + const Offset(3, 3));
      await tester.pumpAndSettle();
      expect(store.repos.tasks.get(id)!.isDone, isTrue);
    });

    testWidgets('a delete has an Undo button: $size', (tester) async {
      final (store, id) = await open(tester, size: size);
      store.deleteTask(id);
      await tester.pumpAndSettle();
      expect(store.repos.tasks.get(id), isNull);
      expect(find.text('Task deleted'), findsOneWidget);
      await tester.tap(key('toast-undo'));
      await tester.pumpAndSettle();
      expect(store.repos.tasks.get(id), isNotNull);
      expect(key('toast-undo'), findsNothing);
      await tester.pump(const Duration(seconds: 6));
    });
  }

  testWidgets('a subtask has a "…" too', (tester) async {
    final (store, id) = await open(tester);
    store.addSubtask(to: id, title: 'Page one');
    final sub = store.subtasks(id).single;
    await tester.pumpAndSettle();
    if (key('task-more-${sub.id}').evaluate().isEmpty) {
      await tester.tap(key('subtasks-$id'));
      await tester.pumpAndSettle();
    }
    await tester.tap(key('task-more-${sub.id}'));
    await tester.pumpAndSettle();
    await tester.tap(line('Delete Subtask'));
    await tester.pumpAndSettle();
    expect(store.subtasks(id), isEmpty);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the Undo button goes when a newer change comes', (tester) async {
    final (store, id) = await open(tester);
    store.deleteTask(id);
    await tester.pumpAndSettle();
    expect(store.toastHasUndo, isTrue);
    final other = store.quickAdd('Other', placement: TaskPlacement.inbox)!.id;
    await tester.pumpAndSettle();
    expect(store.toastHasUndo, isFalse);
    expect(key('toast-undo'), findsNothing);
    store.undoToast();
    expect(store.repos.tasks.get(other), isNotNull);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a message with no Undo lets the press through', (tester) async {
    final (store, _) = await open(tester);
    store.showToast('Hello');
    await tester.pumpAndSettle();
    expect(store.toastHasUndo, isFalse);
    expect(key('toast-undo'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the open notebook has a "…" next to its name', (tester) async {
    final store = plannerStore()..screen = Screen.notes;
    final book = store.newNotebook();
    store.noteSection = NoteSection.notebook(book.id);
    await pumpPlanner(tester, store);
    await tester.tap(key('notes-notebook-menu'));
    await tester.pumpAndSettle();
    expect(line('Rename'), findsOneWidget);
    await tester.tap(line('Delete notebook'));
    await tester.pumpAndSettle();
    expect(store.notebook(book.id), isNull);
    await tester.tap(key('toast-undo'));
    await tester.pumpAndSettle();
    expect(store.notebook(book.id), isNotNull);
    await tester.pump(const Duration(seconds: 6));
  });
}
