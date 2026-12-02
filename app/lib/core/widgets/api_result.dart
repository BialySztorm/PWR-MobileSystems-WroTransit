import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/http_client.dart';

/// A refresh failure must not discard the last successful result for this request.
class ApiResult<T> extends StatelessWidget {
  const ApiResult({
    super.key,
    required this.result,
    required this.onRetry,
    required this.builder,
  });

  final AsyncValue<T> result;
  final VoidCallback onRetry;
  final Widget Function(T) builder;

  @override
  Widget build(BuildContext context) {
    if (result.hasError) {
      final notice = Padding(
        padding: const EdgeInsets.all(8),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('${apiErrorMessage(result.error!)}'
                '${result.hasValue ? ' Showing last known data.' : ''}'),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      );
      if (!result.hasValue) return Center(child: notice);
      return Column(
        children: [notice, Expanded(child: builder(result.requireValue))],
      );
    }
    if (result.hasValue) {
      return Column(
        children: [
          if (result.isLoading) const LinearProgressIndicator(),
          Expanded(child: builder(result.requireValue)),
        ],
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}
