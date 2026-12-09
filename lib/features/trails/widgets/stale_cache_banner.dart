import 'package:flutter/material.dart';

/// Reserved for a future real catalogue repository backed by a local cache.
class StaleCacheBanner extends StatelessWidget {
  const StaleCacheBanner({required this.savedAt, super.key});
  final DateTime savedAt;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.tertiaryContainer,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Showing saved trails from ${savedAt.toLocal()}'),
          ),
        ],
      ),
    ),
  );
}
