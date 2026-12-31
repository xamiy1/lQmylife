import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/study_tips.dart';
import 'health_page.dart' show tr;

/// Tips card (web tipsCardHTML): title, refresh button, numbered tips in random order.
class TipsCard extends StatefulWidget {
  const TipsCard({super.key, required this.ar, required this.en});
  final List<String> ar;
  final List<String> en;

  @override
  State<TipsCard> createState() => _TipsCardState();
}

class _TipsCardState extends State<TipsCard> {
  late List<String> _tips = _pick();

  List<String> _pick() => shuffledTips(I18n.ar ? widget.ar : widget.en, 10);

  @override
  Widget build(BuildContext context) {
    if (_tips.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(tr('نصائح', 'Tips'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
              TextButton(onPressed: () => setState(() => _tips = _pick()), child: Text(tr('تحديث', 'Refresh'))),
            ]),
            for (var i = 0; i < _tips.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(radius: 11, child: Text('${i + 1}', style: const TextStyle(fontSize: 11))),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_tips[i])),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
