import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shiftsync/app/app.dart';
import 'package:shiftsync/app/router.dart';

void main() {
  testWidgets('ShiftSyncApp initialization smoke test', (WidgetTester tester) async {
    final testRouter = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(
            body: Center(child: Text('Focus360 Test Shell')),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          routerProvider.overrideWithValue(testRouter),
        ],
        child: const ShiftSyncApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ShiftSyncApp), findsOneWidget);
    expect(find.text('Focus360 Test Shell'), findsOneWidget);
  });
}
