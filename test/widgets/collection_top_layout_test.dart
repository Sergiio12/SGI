// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/core/floating_ui_state.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/services/app_permissions.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import 'package:second_brain/widgets/collection_header_visibility.dart';
import 'package:second_brain/widgets/collection_top_layout.dart';
import 'package:second_brain/widgets/collection_ui.dart';
import 'package:second_brain/widgets/fixed_messages.dart';
import 'package:second_brain/widgets/search_field.dart';

import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';

Widget _app(Widget child) {
  return ChangeNotifierProvider(
    create: (_) => NotificationController(),
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        appBar: AppBar(title: const Text('App')),
        body: child,
      ),
    ),
  );
}

void main() {
  setUp(() {
    AppPermissions.status.value = AppPermissionStatus.ready;
    collectionHeaderCollapsed.value = false;
  });
  tearDown(() {
    AppPermissions.status.value = null;
    MessageLayout.resetForTest();
    collectionHeaderCollapsed.value = false;
  });

  testWidgets('messages render above the section tip banner', (tester) async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: _app(
          CollectionTopLayout(
            header: const Text('Header'),
            tipScreenId: 'tasks',
            messages: const [
              FixedMessage(
                type: NotificationType.warning,
                title: 'Warning',
                message: 'Warning body',
              ),
            ],
            builder: (context, topInset) => ListView(
              padding: EdgeInsets.only(top: topInset),
              children: const [SizedBox(height: 60, child: Text('Row 0'))],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final message = find.byWidgetPredicate(
      (widget) =>
          widget is SystemMessageCard && widget.message == 'Warning body',
    );
    final tip = find.byKey(const ValueKey('section-tip-tasks'));
    expect(message, findsOneWidget);
    expect(tip, findsOneWidget);
    expect(
      tester.getBottomLeft(message).dy,
      lessThanOrEqualTo(tester.getTopLeft(tip).dy),
    );
  });

  testWidgets('messages scroll away and the header stays pinned', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CollectionTopLayout(
          header: const Text('Header'),
          messages: const [
            FixedMessage(
              type: NotificationType.warning,
              title: 'Warning',
              message: 'Warning body',
            ),
          ],
          builder: (context, topInset) => ListView.builder(
            padding: EdgeInsets.only(top: topInset),
            itemCount: 20,
            itemBuilder: (_, index) =>
                SizedBox(height: 60, child: Text('Row $index')),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final headerTop = tester.getTopLeft(find.text('Header')).dy;
    expect(find.text('Warning'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Row 0')).dy, greaterThan(headerTop));

    await tester.drag(find.byType(ListView), const Offset(0, -260));
    await tester.pumpAndSettle();

    expect(find.text('Header'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Header')).dy,
      lessThanOrEqualTo(headerTop),
    );
    expect(
      tester.getTopLeft(find.text('Warning')).dy,
      lessThan(tester.getTopLeft(find.text('Header')).dy),
    );
  });

  testWidgets('a vertical list inside a horizontal pager still scrolls away', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CollectionTopLayout(
          header: const Text('Header'),
          messages: const [
            FixedMessage(
              type: NotificationType.warning,
              title: 'Warning',
              message: 'Warning body',
            ),
          ],
          builder: (context, topInset) => PageView(
            children: [
              ListView.builder(
                padding: EdgeInsets.only(top: topInset),
                itemCount: 20,
                itemBuilder: (_, index) =>
                    SizedBox(height: 60, child: Text('Row $index')),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final headerTop = tester.getTopLeft(find.text('Header')).dy;
    await tester.drag(find.byType(ListView), const Offset(0, -260));
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Header')).dy,
      lessThanOrEqualTo(headerTop),
    );
    expect(
      tester.getTopLeft(find.text('Warning')).dy,
      lessThan(tester.getTopLeft(find.text('Header')).dy),
    );
  });

  testWidgets('switching the content resets the notices to the top', (
    tester,
  ) async {
    final view = ValueNotifier<int>(0);
    addTearDown(view.dispose);
    await tester.pumpWidget(
      _app(
        CollectionTopLayout(
          header: ValueListenableBuilder<int>(
            valueListenable: view,
            builder: (context, value, _) => TextButton(
              onPressed: () => view.value = value == 0 ? 1 : 0,
              child: const Text('Header'),
            ),
          ),
          messages: const [
            FixedMessage(
              type: NotificationType.warning,
              title: 'Warning',
              message: 'Warning body',
            ),
          ],
          builder: (context, topInset) => ValueListenableBuilder<int>(
            valueListenable: view,
            builder: (context, value, _) => ListView.builder(
              key: ValueKey(value),
              padding: EdgeInsets.only(top: topInset),
              itemCount: 20,
              itemBuilder: (_, index) =>
                  SizedBox(height: 60, child: Text('View $value row $index')),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.drag(find.byType(ListView), const Offset(0, -260));
    await tester.pumpAndSettle();
    final scrolledHeaderTop = tester.getTopLeft(find.text('Header')).dy;

    await tester.tap(find.text('Header'));
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Header')).dy,
      greaterThan(scrolledHeaderTop),
    );
    expect(find.text('View 1 row 0'), findsOneWidget);
  });

  testWidgets('an empty state brings the notices back to the top', (
    tester,
  ) async {
    final empty = ValueNotifier<bool>(false);
    addTearDown(empty.dispose);
    await tester.pumpWidget(
      _app(
        CollectionTopLayout(
          header: ValueListenableBuilder<bool>(
            valueListenable: empty,
            builder: (context, value, _) => TextButton(
              onPressed: () => empty.value = !value,
              child: const Text('Header'),
            ),
          ),
          messages: const [
            FixedMessage(
              type: NotificationType.warning,
              title: 'Warning',
              message: 'Warning body',
            ),
          ],
          builder: (context, topInset) => ValueListenableBuilder<bool>(
            valueListenable: empty,
            builder: (context, value, _) => value
                ? const AppSearchEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Nothing here',
                    message: 'No rows',
                  )
                : ListView.builder(
                    padding: EdgeInsets.only(top: topInset),
                    itemCount: 20,
                    itemBuilder: (_, index) =>
                        SizedBox(height: 60, child: Text('Row $index')),
                  ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final headerTop = tester.getTopLeft(find.text('Header')).dy;
    await tester.drag(find.byType(ListView), const Offset(0, -260));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Header')).dy, lessThan(headerTop));

    await tester.tap(find.text('Header'));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text('Header')).dy, closeTo(headerTop, 1));
    expect(find.text('Warning'), findsOneWidget);
  });

  testWidgets('a floating layer hides the notices and reflows the header', (
    tester,
  ) async {
    addTearDown(FloatingUiState.resetForTest);
    await tester.pumpWidget(
      _app(
        CollectionTopLayout(
          header: const Text('Header'),
          messages: const [
            FixedMessage(
              type: NotificationType.warning,
              title: 'Warning',
              message: 'Warning body',
            ),
          ],
          builder: (context, topInset) => ListView.builder(
            padding: EdgeInsets.only(top: topInset),
            itemCount: 20,
            itemBuilder: (_, index) =>
                SizedBox(height: 60, child: Text('Row $index')),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final expandedHeaderTop = tester.getTopLeft(find.text('Header')).dy;
    expect(find.text('Warning'), findsOneWidget);

    FloatingUiState.setSource('test', true);
    await tester.pump();
    await tester.pump();

    expect(find.text('Warning'), findsNothing);
    final hiddenHeaderTop = tester.getTopLeft(find.text('Header')).dy;
    expect(hiddenHeaderTop, lessThan(expandedHeaderTop));

    FloatingUiState.setSource('test', false);
    await tester.pump();
    await tester.pump();
    expect(find.text('Warning'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Header')).dy,
      closeTo(expandedHeaderTop, 1),
    );
  });

  testWidgets('a header height change moves the content with it', (
    tester,
  ) async {
    final collapsed = ValueNotifier<bool>(false);
    addTearDown(collapsed.dispose);
    await tester.pumpWidget(
      _app(
        CollectionTopLayout(
          header: ValueListenableBuilder<bool>(
            valueListenable: collapsed,
            builder: (context, value, _) => SizedBox(
              height: value ? 30 : 140,
              child: TextButton(
                onPressed: () => collapsed.value = !value,
                child: const Text('Header'),
              ),
            ),
          ),
          builder: (context, topInset) => ListView(
            padding: EdgeInsets.only(top: topInset),
            children: const [SizedBox(height: 60, child: Text('Row 0'))],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final expandedTop = tester.getTopLeft(find.text('Row 0')).dy;
    await tester.tap(find.text('Header'));
    await tester.pump();
    await tester.pump();

    final collapsedTop = tester.getTopLeft(find.text('Row 0')).dy;
    expect(collapsedTop, lessThan(expandedTop - 50));
    expect(
      tester.getBottomLeft(find.text('Header')).dy,
      lessThanOrEqualTo(collapsedTop),
    );
  });

  testWidgets('a window resize remeasures the pinned area', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(
        CollectionTopLayout(
          header: const SizedBox(height: 90, child: Text('Header')),
          messages: const [
            FixedMessage(
              type: NotificationType.warning,
              title: 'Warning',
              message:
                  'A warning long enough to wrap over several lines when the '
                  'window becomes narrower than the usual phone width.',
            ),
          ],
          builder: (context, topInset) => ListView.builder(
            padding: EdgeInsets.only(top: topInset),
            itemCount: 20,
            itemBuilder: (_, index) =>
                SizedBox(height: 60, child: Text('Row $index')),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    tester.view.physicalSize = const Size(900, 600);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomLeft(find.text('Header')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('Row 0')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Warning')).dy,
      lessThan(tester.getTopLeft(find.text('Header')).dy),
    );
  });

  testWidgets('rapid header and notice changes keep a valid geometry', (
    tester,
  ) async {
    final collapsed = ValueNotifier<bool>(false);
    final notices = ValueNotifier<List<FixedMessage>>(const [
      FixedMessage(
        type: NotificationType.warning,
        title: 'Warning',
        message: 'Warning body',
      ),
    ]);
    addTearDown(collapsed.dispose);
    addTearDown(notices.dispose);

    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<List<FixedMessage>>(
          valueListenable: notices,
          builder: (context, messages, _) => CollectionTopLayout(
            header: ValueListenableBuilder<bool>(
              valueListenable: collapsed,
              builder: (context, value, _) => SizedBox(
                height: value ? 30 : 120,
                child: TextButton(
                  onPressed: () => collapsed.value = !value,
                  child: const Text('Header'),
                ),
              ),
            ),
            messages: messages,
            builder: (context, topInset) => ListView.builder(
              padding: EdgeInsets.only(top: topInset),
              itemCount: 20,
              itemBuilder: (_, index) =>
                  SizedBox(height: 60, child: Text('Row $index')),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    for (var i = 0; i < 8; i++) {
      collapsed.value = !collapsed.value;
      await tester.pump();
      notices.value = [
        FixedMessage(
          type: NotificationType.warning,
          title: 'Warning $i',
          message: 'Warning body $i ' * 12,
        ),
        if (i.isEven)
          const FixedMessage(
            type: NotificationType.info,
            title: 'Info',
            message: 'Information body',
          ),
      ];
      await tester.pump();
    }

    collapsed.value = false;
    notices.value = const [];
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    final headerBottom = tester.getBottomLeft(find.text('Header')).dy;
    final rowTop = tester.getTopLeft(find.text('Row 0')).dy;
    expect(headerBottom, lessThanOrEqualTo(rowTop));
  });

  testWidgets('an internal scroll keeps the notices attached when disabled', (
    tester,
  ) async {
    final collapse = ValueNotifier<bool>(false);
    addTearDown(collapse.dispose);

    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<bool>(
          valueListenable: collapse,
          builder: (context, canCollapse, _) => CollectionTopLayout(
            collapseMessagesOnScroll: canCollapse,
            header: const Text('Header'),
            messages: const [
              FixedMessage(
                type: NotificationType.warning,
                title: 'Warning',
                message: 'Warning body',
              ),
            ],
            builder: (context, topInset) => Column(
              children: [
                SizedBox(height: topInset),
                const Text('Toolbar'),
                Expanded(
                  child: ListView.builder(
                    itemCount: 20,
                    itemBuilder: (_, index) =>
                        SizedBox(height: 60, child: Text('Row $index')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final headerTop = tester.getTopLeft(find.text('Header')).dy;
    final toolbarTop = tester.getTopLeft(find.text('Toolbar')).dy;

    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(find.text('Warning'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Header')).dy, closeTo(headerTop, 1));
    expect(tester.getTopLeft(find.text('Toolbar')).dy, closeTo(toolbarTop, 1));

    // Switching the list on lets the same inner scroll collapse the notices,
    // and switching it off brings them back instead of leaving a blank band.
    collapse.value = true;
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -260));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Header')).dy, lessThan(headerTop));

    collapse.value = false;
    await tester.pump();
    await tester.pump();
    expect(find.text('Warning'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Header')).dy, closeTo(headerTop, 1));
    expect(tester.getTopLeft(find.text('Toolbar')).dy, closeTo(toolbarTop, 1));
  });

  testWidgets('accumulated messages reflow header and content', (tester) async {
    await tester.pumpWidget(
      _app(
        CollectionTopLayout(
          header: const Text('Header'),
          messages: const [
            FixedMessage(
              type: NotificationType.warning,
              title: 'Warning one',
              message: 'First warning.',
            ),
            FixedMessage(
              type: NotificationType.warning,
              title: 'Warning two',
              message: 'Second warning.',
            ),
          ],
          builder: (context, topInset) => ListView(
            padding: EdgeInsets.only(top: topInset),
            children: const [SizedBox(height: 60, child: Text('Row 0'))],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final headerTop = tester.getTopLeft(find.text('Header')).dy;
    final rowTop = tester.getTopLeft(find.text('Row 0')).dy;

    expect(find.byType(FixedMessageDeck), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.textContaining('First warning.'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byType(FixedMessageDeck)).dy,
      lessThanOrEqualTo(headerTop),
    );
    expect(
      tester.getBottomLeft(find.text('Header')).dy,
      lessThanOrEqualTo(rowTop),
    );
  });

  testWidgets('collapsing the search header keeps the messages in place', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        CollectionTopLayout(
          header: CollectionSearchHeader(
            controller: controller,
            hintText: 'Search',
            onChanged: (_) {},
            onCleared: () {},
            onClearFilters: () {},
            clearLabel: 'Clear',
          ),
          messages: const [
            FixedMessage(
              type: NotificationType.info,
              title: 'Notice',
              message: 'Notice body',
              actionLabel: 'Open',
              onAction: _noop,
              onClose: _noop,
            ),
          ],
          builder: (context, topInset) => ListView.builder(
            padding: EdgeInsets.only(top: topInset),
            itemCount: 20,
            itemBuilder: (_, index) =>
                SizedBox(height: 60, child: Text('Row $index')),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final noticeTop = tester.getTopLeft(find.text('Notice')).dy;
    expect(find.byType(TextField), findsOneWidget);

    await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(TextField), findsNothing);
    expect(tester.getTopLeft(find.text('Notice')).dy, closeTo(noticeTop, 1));
    final chevron = find.byIcon(Icons.keyboard_arrow_down_rounded);
    final chevronTop = tester.getTopLeft(chevron).dy;
    expect(chevronTop, greaterThan(noticeTop));
    expect(chevronTop, lessThan(tester.getTopLeft(find.text('Row 0')).dy));

    // Scrolling still hides the notice and coming back restores it.
    await tester.drag(find.byType(ListView), const Offset(0, -220));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Notice')).dy, closeTo(noticeTop, 1));

    await tester.tap(chevron);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.getTopLeft(find.text('Notice')).dy, closeTo(noticeTop, 1));
  });
}

void _noop() {}
