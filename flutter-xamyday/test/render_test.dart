// Render checks for the main screens: content must lay out with a real height and fade in to full opacity.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:xamyday/core/app_state.dart';
import 'package:xamyday/core/appearance.dart';
import 'package:xamyday/core/ui_kit.dart';
import 'package:xamyday/sections/home_page.dart';
import 'package:xamyday/sections/life_list_page.dart';
import 'package:xamyday/sections/life_page.dart';
import 'package:xamyday/sections/shell_widgets.dart';

/// Same body structure as the app shell: ambient background, safe area, then the page.
Widget _host(AppState app, Widget page) {
  return MaterialApp(
    theme: buildAppTheme(app.db, dark: false),
    home: Scaffold(
      body: AmbientBackground(
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            Expanded(child: KeyedSubtree(key: const ValueKey('page'), child: page)),
          ]),
        ),
      ),
    ),
  );
}

void _expectRendered(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  final list = find.byType(ListView).first;
  expect(tester.getSize(list).height, greaterThan(200), reason: 'page body has no height');
  final entrances = find.byType(SlideFadeIn);
  expect(entrances, findsWidgets);
  // Every entrance must end fully visible (a stuck 0 would leave the page blank).
  for (final element in find.descendant(of: entrances, matching: find.byType(Opacity)).evaluate()) {
    final w = element.widget as Opacity;
    expect(w.opacity, closeTo(1.0, 0.001), reason: 'entrance animation did not finish');
  }
}

void main() {
  testWidgets('home page renders and its entrance finishes', (tester) async {
    final app = AppState();
    await tester.pumpWidget(_host(app, HomePage(app: app, onOpen: (_) {})));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    _expectRendered(tester);
  });

  testWidgets('life organizing renders and its entrance finishes', (tester) async {
    final app = AppState();
    await tester.pumpWidget(_host(app, LifeOrganizingPage(app: app, onOpen: (_) {})));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    _expectRendered(tester);
  });

  testWidgets('tasks list renders its items', (tester) async {
    final app = AppState();
    app.db['tasks'] = [
      {'id': 't1', 'title': 'Test task', 'done': false, 'createdAt': DateTime.now().millisecondsSinceEpoch},
      {'id': 't2', 'title': 'Second task', 'done': true, 'createdAt': DateTime.now().millisecondsSinceEpoch},
    ];
    await tester.pumpWidget(_host(app, LifeListPage(app: app, type: 'tasks')));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    _expectRendered(tester);
  });
}
