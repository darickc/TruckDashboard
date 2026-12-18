import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../tpms/tpms_state.dart';
import '../app_scope.dart';
import '../shell/nav_buttons.dart';
import '../theme.dart';
import '../widgets/circular_gauge.dart';
import '../widgets/gauge_tile.dart';
import '../widgets/panel.dart';
import '../widgets/badges.dart';
import '../widgets/tap_target.dart';
import 'tyres_screen.dart';

class GaugesScreen extends StatelessWidget {
  const GaugesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.settings, s.tpms.view]),
      builder: (context, _) {
        final profiles = s.config.profiles;
        final profile = profiles.firstWhere((x) => x.id == s.settings.profileId,
            orElse: () => profiles.first);
        final rows = [
          profile.tiles.take(4).toList(),
          if (profile.tiles.length > 4) profile.tiles.skip(4).toList(),
        ];
        return Column(children: [
          SizedBox(
            height: kMinTouch,
            child: Row(children: [
              for (final pr in profiles) ...[
                SizedBox(
                  width: 150,
                  child: TapTarget(
                    key: ValueKey('profile-${pr.id}'),
                    label: '${pr.name} profile',
                    selected: pr.id == profile.id,
                    onTap: () => s.settings.profileId = pr.id,
                    child: Text(pr.name,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: kGap),
              ],
              SizedBox(width: 170, child: TyresButton(view: s.tpms.view.value)),
              const Spacer(),
              if (profile.headerSignalId != null)
                SizedBox(
                  width: 240,
                  child: HeaderReadout(
                      key: ValueKey('header-${profile.id}'), signalId: profile.headerSignalId!),
                ),
            ]),
          ),
          const SizedBox(height: kGap),
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: kGap),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (j, tile) in row.indexed) ...[
                  if (j > 0) const SizedBox(width: kGap),
                  Expanded(child: _tile(tile)),
                ],
                // Keep tile widths constant when a row is short.
                for (var k = row.length; k < 4; k++) ...[
                  const SizedBox(width: kGap),
                  const Expanded(child: SizedBox()),
                ],
              ]),
            ),
          ],
        ]);
      },
    );
  }

  Widget _tile(GaugeTileSpec t) => switch (t.style) {
        GaugeStyle.digital => DigitalGauge(signalId: t.signalId),
        GaugeStyle.circular => CircularGauge(signalId: t.signalId),
        GaugeStyle.compact => Panel(child: Center(child: CompactIndicator(signalId: t.signalId))),
      };
}

/// Opens Tyres (ADR-0057), with the worst state of the wheels shown: the
/// truck's, and the trailer's when it's hitched.
class TyresButton extends StatelessWidget {
  const TyresButton({super.key, required this.view});

  final TpmsView view;

  /// The chip: the worst current state, or nothing to say.
  static (String, TyreState)? summary(TpmsView v) {
    if (!v.live || !v.available) return null;
    const order = [
      TyreState.fastLeak,
      TyreState.low,
      TyreState.hot,
      TyreState.high,
      TyreState.stale,
      TyreState.ok,
    ];
    final states = {for (final t in v.tyres) if (v.shown(t.position)) t.state};
    for (final st in order) {
      if (states.contains(st)) return (tyreStateLabel(st), st);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final chip = summary(view);
    return TapTarget(
      key: const ValueKey('gauges-tyres'),
      label: chip == null ? 'Open Tyres' : 'Open Tyres, ${chip.$1}',
      padding: const EdgeInsets.symmetric(horizontal: 8),
      onTap: () => AppScope.of(context).screens.open(AppScreen.tyres),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(screenIcons[AppScreen.tyres], size: 22, color: p.text),
          const SizedBox(width: 6),
          const Text('Tyres', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          if (chip != null) ...[
            const SizedBox(width: 8),
            Pill(chip.$1, key: const ValueKey('gauges-tyres-chip'), color: tyreColor(chip.$2, p)),
          ],
        ]),
      ),
    );
  }
}
