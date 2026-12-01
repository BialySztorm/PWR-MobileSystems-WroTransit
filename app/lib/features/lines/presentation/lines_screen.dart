import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/api_result.dart';
import '../../favourites/data/favourites_controller.dart';
import '../data/lines_repository.dart';

class LinesScreen extends ConsumerStatefulWidget {
  const LinesScreen({super.key});

  @override
  ConsumerState<LinesScreen> createState() => _LinesScreenState();
}

class _LinesScreenState extends ConsumerState<LinesScreen> {
  Timer? _debounce;

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      ref.read(linesSearchQueryProvider.notifier).state = value;
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(linesSearchQueryProvider);
    final provider = linesListProvider(query);
    final linesAsync = ref.watch(provider);
    final favourites = ref.watch(favouritesControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lines'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(provider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search lines',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: _onQueryChanged,
            ),
          ),
          Expanded(
            child: ApiResult(
              result: linesAsync,
              onRetry: () => ref.invalidate(provider),
              builder: (lines) => ListView.builder(
                itemCount: lines.length,
                itemBuilder: (context, index) {
                  final line = lines[index];
                  final isFavourite =
                      favourites.contains(FavouriteId(FavouriteKind.line, line.routeId));
                  return ListTile(
                    leading: Icon(line.isTram ? Icons.tram : Icons.directions_bus),
                    title: Text(line.longName ?? line.shortName),
                    subtitle: Text(line.shortName),
                    trailing: IconButton(
                      icon: Icon(isFavourite ? Icons.favorite : Icons.favorite_border),
                      onPressed: () => ref
                          .read(favouritesControllerProvider.notifier)
                          .toggle(FavouriteKind.line, line.routeId),
                    ),
                    onTap: () => context.push('/lines/${line.routeId}'),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
