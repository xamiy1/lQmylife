// App shell widgets: theme switch, notices, glass menu, fading divider and the bottom section bar.
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';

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

/// Notifications dialog: overdue and due-today tasks.
Future<void> showNoticesDialog(BuildContext context, AppState app) {
  final items = appNotices(app.db);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.notifications_active_outlined),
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
  );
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
  const GlassMenuItem({required this.icon, required this.label, required this.onTap, this.hint});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? hint;
}

/// Frosted-glass floating menu under the top-bar button: blurred, translucent, rounded rows
/// with a tinted icon chip each. Items close the menu first, then run.
Future<void> showGlassMenu(BuildContext context, List<GlassMenuItem> items) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: I18n.t('more_options'),
    barrierColor: Colors.black.withValues(alpha: 0.12),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (ctx, _, __) {
      final top = MediaQuery.paddingOf(ctx).top + kToolbarHeight + 6;
      final cs = Theme.of(ctx).colorScheme;
      return Padding(
        padding: EdgeInsets.only(top: top, left: 14, right: 14),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: Container(
                width: 260,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cs.surface.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.38)),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.white.withValues(alpha: 0.28), Colors.white.withValues(alpha: 0.04)],
                  ),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 30, offset: const Offset(0, 10))],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final it in items)
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            Navigator.pop(ctx);
                            it.onTap();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                            child: Row(children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  gradient: LinearGradient(colors: [
                                    cs.primary.withValues(alpha: 0.9),
                                    cs.secondary.withValues(alpha: 0.9),
                                  ]),
                                ),
                                child: Icon(it.icon, size: 18, color: Colors.white),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(it.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                  if (it.hint != null)
                                    Text(it.hint!, style: TextStyle(fontSize: 11, color: cs.onSurface.withValues(alpha: 0.6))),
                                ]),
                              ),
                            ]),
                          ),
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
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, -0.06), end: Offset.zero)
            .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack)),
          alignment: Directionality.of(ctx) == TextDirection.rtl ? Alignment.topRight : Alignment.topLeft,
          child: child,
        ),
      ),
    ),
  );
}

/// Soft colour glows behind the page, so the app has depth instead of a flat background.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Stack(fit: StackFit.expand, children: [
      Positioned.fill(child: ColoredBox(color: Theme.of(context).scaffoldBackgroundColor)),
      Positioned(top: -120, right: -90, child: _glow(cs.primary, 280)),
      Positioned(bottom: -140, left: -110, child: _glow(cs.secondary, 320)),
      child,
    ]);
  }

  static Widget _glow(Color c, double size) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [c.withValues(alpha: 0.20), c.withValues(alpha: 0)]),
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
