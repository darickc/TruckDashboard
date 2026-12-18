import 'package:flutter/material.dart';

import '../../model/signal.dart';
import '../../model/units.dart';
import '../../tpms/tpms_state.dart';
import '../app_scope.dart';
import '../banner_alerts.dart';
import '../presentation.dart';
import '../theme.dart';
import '../widgets/badges.dart';
import '../widgets/panel.dart';
import '../widgets/stale_hatch.dart';
import '../widgets/tap_target.dart';

/// Tyre pressure (ADR-0057), laid out as the design review proposed
/// (2026-12-18): the truck and the trailer drawn from above, front up, each
/// wheel's card beside its wheel. A tyre that is fine says nothing but its
/// numbers; only a problem is coloured. A reading's age is always on its
/// card, and a stale one is hatched and marked, never shown as current
/// (rule 4). The spare isn't monitored. Tapping a wheel puts a heard sensor
/// on it. Opened from Gauges.
class TyresScreen extends StatefulWidget {
  const TyresScreen({super.key});

  @override
  State<TyresScreen> createState() => _TyresScreenState();
}

class _TyresScreenState extends State<TyresScreen> {
  /// The wheel being given a sensor, or null.
  TyrePosition? _binding;
  String? _error;

  Future<void> _run(Future<String?> call) async {
    final e = await call;
    if (!mounted) return;
    setState(() {
      _error = e;
      if (e == null) _binding = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.tpms.view, s.settings]),
      builder: (context, _) {
        final v = s.tpms.view.value;
        final units = s.settings.units;
        final binding = _binding;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: binding != null
                  ? _BindView(
                      view: v,
                      position: binding,
                      units: units,
                      onPick: (id) => _run(s.tpms.bind(binding, id)),
                      onCancel: () => setState(() {
                        _binding = null;
                        _error = null;
                      }),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _TruckPanel(view: v, units: units, onTap: (p) => setState(() => _binding = p)),
                        ),
                        const SizedBox(width: kGap),
                        Expanded(
                          child: _TrailerPanel(
                            view: v,
                            units: units,
                            onTap: (p) => setState(() => _binding = p),
                            onHitch: () => _run(s.tpms.setTrailerHitched(!v.trailerHitched)),
                          ),
                        ),
                      ],
                    ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 4),
              Text(
                _error!,
                key: const ValueKey('tyres-error'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, color: Palette.of(context).critical),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A panel's header: its name, then whatever goes at the right. 60 px, the
/// height of the Hitched switch, so both panels' wheels line up.
class _Header extends StatelessWidget {
  const _Header({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: kMinTouch,
    child: Row(
      children: [
        const SizedBox(width: 6),
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        ...children,
      ],
    ),
  );
}

class _TruckPanel extends StatelessWidget {
  const _TruckPanel({required this.view, required this.units, required this.onTap});

  final TpmsView view;
  final UnitSystem units;
  final void Function(TyrePosition) onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final unverified = view.tyres.any((t) => t.reading != null && !t.reading!.verified);
    final problem = !view.live || !view.available;
    return Panel(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            title: 'Truck',
            children: [
              const SizedBox(width: 10),
              if (problem)
                Expanded(
                  child: Text(
                    view.detail.isEmpty ? 'Tyre pressure service unavailable' : view.detail,
                    key: const ValueKey('tyres-detail'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: p.advisory),
                  ),
                ),
              // The chips shrink rather than overflow (a wider font).
              (problem ? Flexible.new : Expanded.new)(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (view.exampleLimits) ...[
                          const SizedBox(width: 6),
                          Pill('EXAMPLE LIMITS', key: const ValueKey('tyres-example-limits'), color: p.advisory),
                        ],
                        if (unverified) ...[const SizedBox(width: 6), const UnverifiedBadge()],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: kGap),
          Expanded(
            child: _Rig(
              view: view,
              units: units,
              trailer: false,
              positions: const [TyrePosition.truckLf, TyrePosition.truckRf, TyrePosition.truckLr, TyrePosition.truckRr],
              onTap: onTap,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrailerPanel extends StatelessWidget {
  const _TrailerPanel({required this.view, required this.units, required this.onTap, required this.onHitch});

  final TpmsView view;
  final UnitSystem units;
  final void Function(TyrePosition) onTap;
  final VoidCallback onHitch;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final hitched = view.trailerHitched;
    return Panel(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            title: 'Trailer',
            children: [
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  // As wide as its words and switch: TapTarget fills what it's given.
                  child: IntrinsicWidth(
                    child: TapTarget(
                      key: const ValueKey('tyres-trailer'),
                      label: hitched ? 'Trailer hitched: tap to unhitch' : 'No trailer: tap to hitch',
                      selected: hitched,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      onTap: onHitch,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              hitched ? 'Hitched' : 'Not hitched',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(width: 10),
                            _Switch(on: hitched),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: kGap),
          Expanded(
            child: hitched
                ? _Rig(
                    view: view,
                    units: units,
                    trailer: true,
                    positions: const [
                      TyrePosition.trailerFl,
                      TyrePosition.trailerFr,
                      TyrePosition.trailerRl,
                      TyrePosition.trailerRr,
                    ],
                    onTap: onTap,
                  )
                : Container(
                    key: const ValueKey('tyres-no-trailer'),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.border, width: 2),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Shrinks first when the banner takes the height.
                        Flexible(
                          child: SizedBox(
                            width: 56,
                            height: 110,
                            child: CustomPaint(
                              painter: _VehiclePainter(trailer: true, palette: p, wheels: const [], ghost: true),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text('No trailer hitched', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(
                          "Its four tyres aren't shown or alerted on. Turn on Hitched when it's back on the ball.",
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, height: 1.4, color: p.textDim),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The Hitched switch's look (the whole button is the touch target).
class _Switch extends StatelessWidget {
  const _Switch({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      width: 44,
      height: 24,
      padding: const EdgeInsets.all(3),
      alignment: on ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(color: on ? p.accent : p.border, borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(color: on ? p.background : p.textDim, shape: BoxShape.circle),
      ),
    );
  }
}

/// The colour a tyre's state is drawn in, or null when there's nothing to
/// say (fine, or no sensor).
Color? tyreProblemColor(TyreState s, Palette p) => switch (s) {
  TyreState.low || TyreState.fastLeak || TyreState.hot => p.critical,
  TyreState.high => p.advisory,
  TyreState.stale => p.stale,
  _ => null,
};

/// The colour a tyre's state is summarised in (Gauges' Tyres button).
Color tyreColor(TyreState s, Palette p) => tyreProblemColor(s, p) ?? (s == TyreState.ok ? p.ok : p.stale);

String tyreStateLabel(TyreState s) => switch (s) {
  TyreState.noSensor => 'NO SENSOR',
  TyreState.waiting => 'WAITING',
  TyreState.ok => 'OK',
  TyreState.low => 'LOW',
  TyreState.high => 'HIGH',
  TyreState.hot => 'HOT',
  TyreState.fastLeak => 'LEAK',
  TyreState.stale => 'STALE',
  TyreState.unknown => '?',
};

/// Two wheels' cards each side of the vehicle drawn from above, front up:
/// [positions] is front-left, front-right, rear-left, rear-right.
class _Rig extends StatelessWidget {
  const _Rig({
    required this.view,
    required this.units,
    required this.trailer,
    required this.positions,
    required this.onTap,
  });

  final TpmsView view;
  final UnitSystem units;
  final bool trailer;
  final List<TyrePosition> positions;
  final void Function(TyrePosition) onTap;

  Tyre _tyre(TyrePosition p) => view.tyre(p) ?? Tyre(position: p, state: TyreState.unknown);

  Widget _card(TyrePosition p) => Expanded(
    child: _TyreCard(tyre: _tyre(p), view: view, units: units, onTap: () => onTap(p)),
  );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final wheels = [for (final pos in positions) view.live ? tyreProblemColor(_tyre(pos).state, p) : p.stale];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            children: [
              _card(positions[0]),
              const SizedBox(height: kGap),
              _card(positions[2]),
            ],
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 56,
          child: CustomPaint(
            painter: _VehiclePainter(trailer: trailer, palette: p, wheels: wheels),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            children: [
              _card(positions[1]),
              const SizedBox(height: kGap),
              _card(positions[3]),
            ],
          ),
        ),
      ],
    );
  }
}

/// A truck or trailer from above, front up, 56 px wide, its wheels level
/// with the middles of the two rows of cards beside it. [wheels]: each
/// wheel's colour (front-left, front-right, rear-left, rear-right), null
/// for the usual grey.
class _VehiclePainter extends CustomPainter {
  _VehiclePainter({required this.trailer, required this.palette, required this.wheels, this.ghost = false});

  final bool trailer;
  final Palette palette;
  final List<Color?> wheels;

  /// Outline only, for "no trailer".
  final bool ghost;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final line = Paint()
      ..color = palette.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final grey = palette.stale.withValues(alpha: 0.55);
    final top = trailer ? 30.0 : 6.0;
    final r = RRect.fromLTRBR(9, top, 47, h - 6, Radius.circular(trailer ? 6 : 12));
    if (trailer) {
      final tongue = Path()
        ..moveTo(28, 0)
        ..lineTo(18, top)
        ..lineTo(38, top)
        ..close();
      canvas.drawPath(tongue, line);
    }
    if (!ghost) canvas.drawRRect(r, Paint()..color = palette.surfaceHigh);
    canvas.drawRRect(r, line);
    if (ghost) return;
    if (!trailer) {
      // The cab's windscreen and roof, and the front, pointing up.
      final cab = h * 0.23;
      canvas.drawLine(Offset(12, cab), Offset(44, cab), line);
      canvas.drawLine(Offset(12, cab + h * 0.13), Offset(44, cab + h * 0.13), line);
      final nose = Path()
        ..moveTo(28, 18)
        ..lineTo(21, 28)
        ..lineTo(35, 28)
        ..close();
      canvas.drawPath(nose, Paint()..color = grey);
    }
    final row = (h - kGap) / 2;
    final ys = [row / 2, h - row / 2];
    for (final (i, y) in [ys[0], ys[0], ys[1], ys[1]].indexed) {
      final x = i.isEven ? 0.0 : 47.0;
      final c = i < wheels.length ? wheels[i] : null;
      canvas.drawRRect(RRect.fromLTRBR(x, y - 20, x + 9, y + 20, const Radius.circular(3)), Paint()..color = c ?? grey);
    }
  }

  @override
  bool shouldRepaint(_VehiclePainter old) =>
      old.trailer != trailer || old.palette != palette || old.ghost != ghost || !_same(old.wheels, wheels);

  static bool _same(List<Color?> a, List<Color?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _TyreCard extends StatelessWidget {
  const _TyreCard({required this.tyre, required this.view, required this.units, required this.onTap});

  final Tyre tyre;
  final TpmsView view;
  final UnitSystem units;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final t = tyre;
    final r = t.reading;
    final live = view.live;
    final current = live && t.isCurrent;
    final state = live ? t.state : TyreState.unknown;
    final problem = live ? tyreProblemColor(state, p) : p.stale;
    // Low, high, hot or a leak, from a current reading: tinted and bordered.
    final alarm = current && problem != null;
    final chip = !live
        ? 'NO DATA'
        : problem != null
        ? tyreStateLabel(state)
        : null;
    final unit = displayUnitFor(Quantity.pressure, units);
    final number = r == null ? '—' : unit.convert(r.pressureKpa).toStringAsFixed(unit.decimals);
    final age = r == null ? '' : formatAge(r.age);
    final line = switch (state) {
      _ when !live => r == null ? 'No service' : 'No service · last $age ago',
      TyreState.noSensor => 'Tap to add a sensor',
      TyreState.waiting => 'Not heard yet',
      TyreState.stale => 'Not heard for $age',
      TyreState.low || TyreState.high => 'Target ${formatTyrePressure(t.targetKpa, units)} · $age',
      TyreState.fastLeak => 'Losing air · $age',
      _ => [if (r?.temperatureC != null) formatTyreTemperature(r!.temperatureC!, units), age].join(' · '),
    };
    final label = [
      t.position.label,
      if (r != null) formatTyrePressure(r.pressureKpa, units),
      chip ?? (state == TyreState.ok ? 'OK' : tyreStateLabel(state)),
      line,
    ].join(', ');
    final textColor = current ? p.text : p.textDim;
    return TapTarget(
      key: ValueKey('tyre-${t.position.name}'),
      label: label,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: SizedBox.expand(
        child: Stack(
          children: [
            if (r != null && !current) Positioned.fill(child: StaleHatch(color: p.stale)),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: alarm ? problem.withValues(alpha: 0.16) : null,
                  borderRadius: BorderRadius.circular(10),
                  border: problem == null ? null : Border.all(color: problem, width: alarm ? 2 : 1),
                ),
                padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            t.position.cardLabel,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, height: 1.15, color: alarm ? p.text : p.textDim),
                          ),
                        ),
                        if (chip != null) ...[
                          const SizedBox(width: 4),
                          Flexible(
                            flex: 2,
                            child: Align(
                              alignment: Alignment.topRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Pill(chip, color: problem ?? p.stale, filled: true),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                number,
                                key: ValueKey('tyre-value-${t.position.name}'),
                                style: TextStyle(
                                  fontSize: 44,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: tabular,
                                  color: textColor,
                                ),
                              ),
                              if (r != null) ...[
                                const SizedBox(width: 4),
                                Text(unit.label, style: TextStyle(fontSize: 15, color: p.textDim)),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    Text(
                      line,
                      key: ValueKey('tyre-line-${t.position.name}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontFeatures: tabular,
                        fontWeight: state == TyreState.stale ? FontWeight.w600 : FontWeight.w400,
                        color: alarm || state == TyreState.stale ? p.text : p.textDim,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "strong signal", "fair signal", "weak signal" from dBm; empty when
/// unknown. Examples, for telling sensors apart, not a range promise.
String _signal(int dbm) => dbm == 0
    ? ''
    : dbm >= -67
    ? 'strong signal'
    : dbm >= -80
    ? 'fair signal'
    : 'weak signal';

/// Under this a sensor is off a tyre: 5 psi (crates/tpms's OFF_TYRE_KPA).
const _offTyreKpa = 34.5;

/// Puts a heard sensor on [position], or takes its sensor off. A sensor
/// just screwed onto a valve comes first ("Just fitted"); then the rest,
/// strongest first; then devices heard that can't be read (the bench
/// capture's first question, ADR-0057).
class _BindView extends StatelessWidget {
  const _BindView({
    required this.view,
    required this.position,
    required this.units,
    required this.onPick,
    required this.onCancel,
  });

  final TpmsView view;
  final TyrePosition position;
  final UnitSystem units;
  final void Function(String sensorId) onPick;
  final VoidCallback onCancel;

  static const _truck = [TyrePosition.truckLf, TyrePosition.truckRf, TyrePosition.truckLr, TyrePosition.truckRr];
  static const _trailer = [
    TyrePosition.trailerFl,
    TyrePosition.trailerFr,
    TyrePosition.trailerRl,
    TyrePosition.trailerRr,
  ];

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final current = view.tyre(position)?.sensorId ?? '';
    List<Color?> mark(List<TyrePosition> ps) => [for (final x in ps) x == position ? p.accent : null];
    final unit = displayUnitFor(Quantity.pressure, units);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 236,
          child: Panel(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Sensor for', style: TextStyle(fontSize: 13, color: p.textDim)),
                const SizedBox(height: 4),
                Text(
                  position.fullLabel,
                  key: const ValueKey('tyres-bind-title'),
                  maxLines: 2,
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.15),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 56,
                        height: 150,
                        child: CustomPaint(
                          painter: _VehiclePainter(trailer: false, palette: p, wheels: mark(_truck)),
                        ),
                      ),
                      const SizedBox(width: 14),
                      SizedBox(
                        width: 56,
                        height: 150,
                        child: CustomPaint(
                          painter: _VehiclePainter(trailer: true, palette: p, wheels: mark(_trailer)),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  current.isEmpty ? 'No sensor on this wheel yet.' : 'On it now: $current',
                  maxLines: 2,
                  style: TextStyle(fontSize: 13, color: p.textDim),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: kMinTouch,
                  child: TapTarget(
                    key: const ValueKey('tyres-bind-cancel'),
                    label: 'Cancel',
                    onTap: onCancel,
                    child: const Text('Cancel', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: kGap),
        Expanded(
          child: Panel(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Sensors heard, on no wheel', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: kGap),
                Expanded(
                  child: ListView(
                    children: [
                      if (current.isNotEmpty)
                        _row(
                          'tyres-unbind',
                          'Take the sensor off ${position.label}',
                          false,
                          Text(
                            'Take sensor $current off this wheel',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.advisory),
                          ),
                          () => onPick(''),
                          height: kMinTouch,
                        ),
                      if (view.heard.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            "No sensor heard that isn't already on a wheel.",
                            key: const ValueKey('tyres-none-heard'),
                            style: TextStyle(fontSize: 15, color: p.textDim),
                          ),
                        ),
                      for (final h in view.heard) _heard(h, p, unit),
                      Padding(
                        padding: const EdgeInsets.only(top: 2, bottom: kGap),
                        child: Text(
                          "Screw the sensor onto the valve: it jumps to the tyre's pressure and comes to the top. "
                          'Tap it to put it on this wheel.',
                          key: const ValueKey('tyres-bind-tip'),
                          style: TextStyle(fontSize: 13, height: 1.4, color: p.textDim),
                        ),
                      ),
                      for (final u in view.unsupported)
                        Padding(
                          padding: const EdgeInsets.only(bottom: kGap),
                          child: Text(
                            'Also heard: ${u.address}, ${u.family}: ${u.detail}',
                            key: ValueKey('tyres-unsupported-${u.address}'),
                            style: TextStyle(fontSize: 13, height: 1.4, color: p.advisory),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _heard(HeardSensor h, Palette p, DisplayUnit unit) {
    final name = h.label.isEmpty ? h.sensorId : '${h.label} · ${h.sensorId}';
    final sub = [
      if (h.justFitted)
        'Jumped to ${formatTyrePressure(h.reading.pressureKpa, units)} ${formatAge(h.fittedAge!)} ago'
      else if (h.reading.pressureKpa < _offTyreKpa)
        'Off a tyre · ${formatAge(h.reading.age)}'
      else
        '${h.reading.family} · ${formatAge(h.reading.age)}',
      _signal(h.reading.rssiDbm),
    ].where((x) => x.isNotEmpty).join(' · ');
    return _row(
      'tyres-heard-${h.sensorId}',
      'Put sensor ${h.label.isEmpty ? h.sensorId : h.label} on ${position.label}'
          '${h.justFitted ? ', just fitted' : ''}',
      h.justFitted,
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, fontFeatures: tabular),
                      ),
                    ),
                    if (h.justFitted) ...[
                      const SizedBox(width: 8),
                      Pill('JUST FITTED', key: ValueKey('tyres-fitted-${h.sensorId}'), color: p.accent, filled: true),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.textDim, fontFeatures: tabular),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            unit.convert(h.reading.pressureKpa).toStringAsFixed(unit.decimals),
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, fontFeatures: tabular),
          ),
          const SizedBox(width: 4),
          Text(unit.label, style: TextStyle(fontSize: 14, color: p.textDim)),
        ],
      ),
      () => onPick(h.sensorId),
    );
  }

  Widget _row(String key, String semantics, bool selected, Widget child, VoidCallback onTap, {double height = 72}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: kGap),
        child: SizedBox(
          height: height,
          child: TapTarget(
            key: ValueKey(key),
            label: semantics,
            selected: selected,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            onTap: onTap,
            child: child,
          ),
        ),
      );
}
