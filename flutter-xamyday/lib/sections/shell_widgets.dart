// App shell widgets: theme switch, notices, glass menu, fading divider and the bottom section bar.
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';

/// Light / dark switch: the sun and moon turn into each other.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final dark = app.db['dark'] == true;
    return Tooltip(
      message: I18n.t('dark_mode'),
      child: IconButton(
        onPressed: () => app.setDark(!dark),
        icon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          transitionBuilder: (child, anim) => RotationTransition(
            turns: Tween<double>(begin: 0.5, end: 1).animate(anim),
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: Icon(
            dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            key: ValueKey<bool>(dark),
          ),
        ),
      ),
    );
  }
}

/// An app notice derived from the tasks: overdue or due today, not done yet.
class AppNotice {
  const AppNotice(this.title, this.overdue, this.at);
  final String title;
  final bool overdue;
  final int at;
}

List<AppNotice> appNotices(Map<String, dynamic> db) {
  final now = DateTime.now();
  final out = <AppNotice>[];
  final tasks = db['tasks'];
  if (tasks is! List) return out;
  for (final e in tasks.whereType<Map>()) {
    if (e['done'] == true) continue;
    final due = e['dueAt'];
    if (due is! num || due == 0) continue;
    final d = DateTime.fromMillisecondsSinceEpoch(due.toInt());
    final isToday = d.year == now.year && d.month == now.month && d.day == now.day;
    final overdue = d.isBefore(now) && !isToday;
    if (!overdue && !isToday) continue;
    out.add(AppNotice((e['title'] ?? '').toString(), overdue, due.toInt()));
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

/// Notifications button with a count badge; opens the notices dialog.
class NoticeButton extends StatelessWidget {
  const NoticeButton({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final items = appNotices(app.db);
    return Tooltip(
      message: I18n.t('notifications'),
      child: IconButton(
        onPressed: () => showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(I18n.t('notifications')),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360, maxHeight: 420),
              child: items.isEmpty
                  ? Text(I18n.t('no_notifications'))
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final n in items.take(30))
                          ListTile(
                            dense: true,
                            leading: Icon(
                              n.overdue ? Icons.warning_amber_rounded : Icons.event_outlined,
                              color: n.overdue ? Colors.orange : Theme.of(ctx).colorScheme.primary,
                            ),
                            title: Text(n.title),
                            subtitle: Text(I18n.t(n.overdue ? 'notif_overdue' : 'notif_today')),
                          ),
                      ],
                    ),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(I18n.t('close')))],
          ),
        ),
        icon: Badge(
          isLabelVisible: items.isNotEmpty,
          label: Text('${items.length}'),
          child: const Icon(Icons.notifications_outlined),
        ),
      ),
    );
  }
}

/// Subscription status: a placeholder dialog until subscriptions are added.
Future<void> showSubscriptionDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.workspace_premium_outlined),
      title: Text(I18n.t('subscription')),
      content: Text(I18n.t('subscription_soon')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(I18n.t('close')))],
    ),
  );
}

class GlassMenuItem {
  const GlassMenuItem({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// Frosted-glass floating menu under the top-bar button (blurred, translucent card).
Future<void> showGlassMenu(BuildContext context, List<GlassMenuItem> items) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: I18n.t('more_options'),
    barrierColor: Colors.black.withValues(alpha: 0.08),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, _, __) {
      final top = MediaQuery.paddingOf(ctx).top + kToolbarHeight + 6;
      final cs = Theme.of(ctx).colorScheme;
      return Padding(
        padding: EdgeInsets.only(top: top, left: 12, right: 12),
        child: Align(
          alignment: AlignmentDirectional.topEnd,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                width: 230,
                decoration: BoxDecoration(
                  color: cs.surface.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 24)],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final it in items)
                        ListTile(
                          leading: Icon(it.icon, color: cs.primary),
                          title: Text(it.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                          onTap: () {
                            Navigator.pop(ctx);
                            it.onTap();
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (ctx, anim, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.92, end: 1).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack)),
        alignment: Directionality.of(ctx) == TextDirection.rtl ? Alignment.topLeft : Alignment.topRight,
        child: child,
      ),
    ),
  );
}

/// Thin line that fades out at both ends.
class FadeDivider extends StatelessWidget {
  const FadeDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return Container(
      height: 2,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.transparent, c.withValues(alpha: 0.7), c.withValues(alpha: 0.7), Colors.transparent],
          stops: const [0, 0.2, 0.8, 1],
        ),
      ),
    );
  }
}

class SectionNavItem {
  const SectionNavItem(this.page, this.labelKey, this.icon);
  final String page;
  final String labelKey;
  final IconData icon;
}

/// Floating glass bottom bar: rounded, blurred, with a soft highlight under the selected entry.
class SectionNavBar extends StatelessWidget {
  const SectionNavBar({super.key, required this.items, required this.active, required this.onTap});
  final List<SectionNavItem> items;
  final String active;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              height: 70,
              decoration: BoxDecoration(
                color: cs.surface.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white.withValues(alpha: 0.32)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 22, offset: const Offset(0, 6))],
              ),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                itemCount: items.length,
                itemBuilder: (ctx, i) {
                  final it = items[i];
                  final selected = it.page == active;
                  final color = selected ? cs.primary : cs.onSurface.withValues(alpha: 0.65);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onTap(it.page);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: selected
                              ? LinearGradient(colors: [
                                  cs.primary.withValues(alpha: 0.22),
                                  cs.secondary.withValues(alpha: 0.16),
                                ])
                              : null,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedScale(
                              scale: selected ? 1.12 : 1,
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutBack,
                              child: Icon(it.icon, size: 22, color: color),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              I18n.t(it.labelKey),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                color: color,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
