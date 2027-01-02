import 'package:flutter/material.dart';

import '../core/i18n.dart';

/// Placeholder for the web's "coming soon" study labs (study-chemistry-lab, study-physics-space).
/// Same title, heading and description as the web cards. Shown as in development, launching soon. Not functional yet.
class LabPlaceholderPage extends StatelessWidget {
  const LabPlaceholderPage({
    super.key,
    required this.titleAr,
    required this.titleEn,
    required this.headAr,
    required this.headEn,
    required this.bodyAr,
    required this.bodyEn,
  });
  final String titleAr;
  final String titleEn;
  final String headAr;
  final String headEn;
  final String bodyAr;
  final String bodyEn;

  @override
  Widget build(BuildContext context) {
    final ar = I18n.ar;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(ar ? titleAr : titleEn, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Chip(label: Text(ar ? 'قيد التطوير · تُطلق قريباً' : 'In development · Launching soon')),
                const SizedBox(height: 8),
                Text(ar ? headAr : headEn, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(ar ? bodyAr : bodyEn),
                const SizedBox(height: 12),
                Text(ar ? 'هذا القسم قيد التطوير وسيُطلق قريباً.' : 'This section is in development and will launch soon.', style: TextStyle(fontSize: 12, color: muted)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
