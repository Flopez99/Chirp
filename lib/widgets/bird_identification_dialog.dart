import 'package:flutter/material.dart';

import '../models/bird.dart';

/// Visual rankings are displayed as returned; catalogue data only enables saving.
class BirdIdentificationDialog extends StatelessWidget {
  final Map<String, dynamic> result;

  const BirdIdentificationDialog({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    // Accept the previous backend response while frontend/backend roll out.
    final suggestions =
        (result['suggestions'] ?? result['alternatives'] ?? []) as List;
    final broader = result['broader_identification'] as String? ?? '';
    final note = result['note'] as String? ?? '';
    final advice = result['photo_advice'] as String? ?? '';
    return AlertDialog(
      title: Text(
        suggestions.isEmpty ? 'Species uncertain' : 'Suggested birds',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'These are visual suggestions. Confirm the bird before saving.',
              ),
              if (broader.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Broader identification: $broader',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
              if (note.isNotEmpty) ...[const SizedBox(height: 12), Text(note)],
              if (advice.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('For a better ID: $advice'),
              ] else if (suggestions.isEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Try a clearer photo or a different angle, or choose the bird manually.',
                ),
              ],
              const SizedBox(height: 12),
              for (var index = 0; index < suggestions.length; index++)
                _suggestion(
                  context,
                  Map<String, dynamic>.from(suggestions[index] as Map),
                  index,
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Choose manually / try another photo'),
        ),
      ],
    );
  }

  Widget _suggestion(
    BuildContext context,
    Map<String, dynamic> suggestion,
    int index,
  ) {
    final birdJson = suggestion['bird'];
    final bird =
        birdJson is Map
            ? Bird.fromJson(Map<String, dynamic>.from(birdJson))
            : null;
    final name = bird?.name ?? suggestion['name'] as String? ?? 'Unknown bird';
    final scientific =
        bird?.scientificName ?? suggestion['scientificName'] as String? ?? '';
    final reason =
        suggestion['reason'] as String? ??
        ((suggestion['reasons'] as List?)?.join(' ') ??
            'Possible visual match');
    final rank = suggestion['rank'] ?? index + 1;
    return Card(
      child: ListTile(
        key: ValueKey('bird-suggestion-$index'),
        leading: SizedBox(
          width: 48,
          height: 48,
          child:
              bird?.photoUrl == null
                  ? const Icon(Icons.image_outlined)
                  : ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child:
                        bird!.photoUrl!.startsWith('http')
                            ? Image.network(
                              bird.photoUrl!,
                              fit: BoxFit.cover,
                              webHtmlElementStrategy:
                                  WebHtmlElementStrategy.fallback,
                              errorBuilder:
                                  (_, __, ___) =>
                                      const Icon(Icons.image_outlined),
                            )
                            : Image.asset(
                              bird.photoUrl!,
                              fit: BoxFit.cover,
                              errorBuilder:
                                  (_, __, ___) =>
                                      const Icon(Icons.image_outlined),
                            ),
                  ),
        ),
        onTap: bird == null ? null : () => Navigator.pop(context, bird),
        title: Text('$rank. $name'),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (scientific.isNotEmpty)
                Text(
                  scientific,
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              if (reason.isNotEmpty) Text(reason),
              const SizedBox(height: 6),
              Text(
                bird == null
                    ? 'Not in our catalogue yet; this suggestion cannot be saved.'
                    : 'Tap to select',
              ),
            ],
          ),
        ),
        trailing:
            bird == null
                ? const Icon(Icons.info_outline)
                : const Icon(Icons.chevron_right),
      ),
    );
  }
}
