import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wrotransit_app/core/network/http_client.dart';
import 'package:wrotransit_app/core/network/providers.dart';
import 'package:wrotransit_app/main.dart';

void main() {
  testWidgets('app starts on Map tab with all five navigation tabs', (tester) async {
    final api = ApiClient(client: MockClient((_) async => http.Response('[]', 200)));
    addTearDown(api.close);
    await tester.pumpWidget(ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(api)],
      child: const WroTransitApp(),
    ));
    await tester.pump();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('Stops'), findsOneWidget);
    expect(find.text('Lines'), findsOneWidget);
    expect(find.text('Favourites'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    // Dispose the map so its periodic polling timer is cancelled.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
