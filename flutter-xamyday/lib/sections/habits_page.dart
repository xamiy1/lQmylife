// Web routes.habits = renderList('habits') (life-app/index.html 4657). Shared page: life_list_page.dart.
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import 'life_list_page.dart';

class HabitsPage extends StatelessWidget {
  const HabitsPage({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) => LifeListPage(app: app, type: 'habits');
}
