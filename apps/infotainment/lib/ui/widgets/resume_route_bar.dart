import 'package:flutter/material.dart';

import '../../nav/route_state.dart';
import '../app_scope.dart';
import '../presentation.dart';
import '../theme.dart';
import 'tap_target.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// When an offered destination was set, in the dashboard's local time:
/// "set at 2:14 PM" today, "set Mon 2:14 PM" another day. Empty when not
/// known. The time it was set, not an age: after a power cut the clock may
/// not be right yet (ADR-0054).
String resumeSetAt(DateTime? setAt, DateTime now) {
  if (setAt == null) return '';
  final t = setAt.toLocal();
  final n = now.toLocal();
  final today = t.year == n.year && t.month == n.month && t.day == n.day;
  return today ? 'set at ${formatClock(t)}' : 'set ${_weekdays[t.weekday - 1]} ${formatClock(t)}';
}

/// The destination navigation offers to resume after a restart: the truck
/// turned off with a route on, at a gas stop (ADR-0054, owner 2026-11-30).
/// Over the bottom of the screen area on every screen until it is resumed,
/// dismissed or replaced by a new destination. Resume sets that destination
/// and opens the Navigation screen; Dismiss forgets it. Nothing shows
/// without a live link to navigation, with routing unavailable, or while a
/// destination is set.
class ResumeRouteBar extends StatelessWidget {
  const ResumeRouteBar({super.key, this.now = DateTime.now});

  /// The wall clock, for "set at" (tests pass their own).
  final DateTime Function() now;

  /// The buttons (60 px), 4 px around them and the 2 px border.
  static const height = kMinTouch + kGap + 4;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ValueListenableBuilder(
      valueListenable: s.route.state,
      builder: (context, view, _) {
        final offer = view.resumeOffer;
        if (offer == null) return const SizedBox.shrink();
        return _bar(context, s, offer);
      },
    );
  }

  Widget _bar(BuildContext context, AppServices s, ResumeOffer offer) {
    final p = Palette.of(context);
    final to = offer.name.isEmpty ? 'the point on the map' : offer.name;
    final second = [
      if (offer.detail.isNotEmpty) offer.detail,
      resumeSetAt(offer.setAt, now()),
    ].where((t) => t.isNotEmpty).join(' · ');
    return Container(
      key: const ValueKey('resume-route'),
      height: height,
      padding: const EdgeInsets.fromLTRB(12, kGap / 2, kGap / 2, kGap / 2),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.accent, width: 2),
      ),
      child: Row(children: [
        Icon(Icons.directions_rounded, size: 30, color: p.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Resume the route to $to?',
                key: const ValueKey('resume-route-title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text)),
            if (second.isNotEmpty)
              Text(second,
                  key: const ValueKey('resume-route-detail'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: p.textDim)),
          ]),
        ),
        const SizedBox(width: kGap),
        TapTarget(
          key: const ValueKey('resume-route-go'),
          label: 'Resume the route to $to',
          fill: p.accent,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          onTap: () {
            s.route.setDestination(offer.destination, name: offer.name, detail: offer.detail);
            s.screens.open(AppScreen.navigation);
          },
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.navigation_rounded, size: 24, color: TapTarget.onFill(p.accent)),
            const SizedBox(width: 8),
            Text('Resume',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: TapTarget.onFill(p.accent))),
          ]),
        ),
        const SizedBox(width: kGap),
        TapTarget(
          key: const ValueKey('resume-route-dismiss'),
          label: 'Dismiss the route to $to',
          onTap: s.route.clearRoute,
          child: Icon(Icons.close_rounded, size: 28, color: p.text),
        ),
      ]),
    );
  }
}
