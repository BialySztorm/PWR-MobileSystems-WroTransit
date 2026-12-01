import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/api_result.dart';
import '../data/lines_repository.dart';

class LineDetailScreen extends ConsumerWidget {
  const LineDetailScreen({super.key, required this.lineId});

  final String lineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lineAsync = ref.watch(lineProvider(lineId));
    final routeAsync = ref.watch(lineRouteProvider(lineId));

    void refresh() {
      ref.invalidate(lineProvider(lineId));
      ref.invalidate(lineRouteProvider(lineId));
    }

    return Scaffold(
      appBar: AppBar(
        actions: [IconButton(tooltip: 'Refresh', onPressed: refresh, icon: const Icon(Icons.refresh))],
        title: lineAsync.when(
          data: (line) => Text('${line.shortName} · ${line.longName ?? line.shortName}'),
          loading: () => const Text('Line'),
          error: (_, __) => Text(lineAsync.valueOrNull?.shortName ?? 'Line'),
        ),
      ),
      body: ApiResult(
        result: routeAsync,
        onRetry: refresh,
        builder: (route) => ListView.builder(
          itemCount: route.stops.length,
          itemBuilder: (context, index) {
            final routeStop = route.stops[index];
            return ListTile(
              leading: CircleAvatar(child: Text('${index + 1}')),
              title: Text(routeStop.stop.name),
            );
          },
        ),
      ),
    );
  }
}
