import 'package:flutter/material.dart';

import '../core/i18n.dart';

/// Visual placeholder for the web's "coming soon" study labs (study-chemistry-lab, study-physics-space).
/// Not functional yet, same as the web cards.
class LabPlaceholderPage extends StatelessWidget {
  const LabPlaceholderPage({super.key, required this.titleAr, required this.titleEn, required this.bodyAr, required this.bodyEn});
  final String titleAr;
  final String titleEn;
  final String bodyAr;
  final String bodyEn;

  @override
  Widget build(BuildContext context) {
    final ar = I18n.ar;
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
                Chip(label: Text(ar ? 'قريبا' : 'Coming soon')),
                const SizedBox(height: 8),
                Text(ar ? bodyAr : bodyEn),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
