import 'package:flutter/material.dart';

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

/// Tyre pressure (ADR-0057): the truck's four wheels and spare, and the
/// trailer's four when it's hitched, as services/tpms reports them. A
/// reading's age is always shown; a stale one is hatched and marked, never
/// shown as current (rule 4). Tapping a wheel puts a heard sensor on it.
/// Opened from Gauges.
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
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _TopRow(
            view: v,
            onTrailer: () => _run(s.tpms.setTrailerHitched(!v.trailerHitched)),
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(_error!, key: const ValueKey('tyres-error'),
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, color: Palette.of(context).critical)),
          ],
          const SizedBox(height: kGap),
          Expanded(
            child: binding != null
                ? _BindPanel(
                    view: v,
                    position: binding,
                    units: units,
                    onPick: (id) => _run(s.tpms.bind(binding, id)),
                    onCancel: () => setState(() {
                      _binding = null;
                      _error = null;
                    }),
                  )
                : _Wheels(view: v, units: units, onTap: (p) => setState(() => _binding = p)),
          ),
        ]);
      },
    );
  }
}

class _TopRow extends StatelessWidget {
  const _TopRow({required this.view, required this.onTrailer});

  final TpmsView view;
  final VoidCallback onTrailer;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final unverified = view.tyres.any((t) => t.reading != null && !t.reading!.verified);
    final problem = !view.live || !view.available;
    return SizedBox(
      height: kMinTouch,
      child: Row(children: [
        SizedBox(
          width: 220,
          child: TapTarget(
            key: const ValueKey('tyres-trailer'),
            label: view.trailerHitched ? 'Trailer hitched: tap to unhitch' : 'No trailer: tap to hitch',
            selected: view.trailerHitched,
            onTap: onTrailer,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(view.trailerHitched ? Icons.rv_hookup_rounded : Icons.link_off_rounded, size: 24, color: p.text),
                const SizedBox(width: 8),
                Text(view.trailerHitched ? 'Trailer hitched' : 'No trailer',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
        const SizedBox(width: kGap * 2),
        Expanded(
          child: Text(
            problem
                ? (view.detail.isEmpty ? 'Tyre pressure service unavailable' : view.detail)
                : view.simulated
                    ? 'Simulated sensors: no radio'
                    : view.adapter.isEmpty
                        ? 'Listening'
                        : 'Listening on ${view.adapter}',
            key: const ValueKey('tyres-detail'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, color: problem ? p.advisory : p.textDim),
          ),
        ),
        if (view.exampleLimits) ...[
          const SizedBox(width: kGap),
          Pill('EXAMPLE LIMITS', key: const ValueKey('tyres-example-limits'), color: p.advisory),
        ],
        if (unverified) ...[
          const SizedBox(width: kGap),
          const UnverifiedBadge(),
        ],
      ]),
    );
  }
}

class _Wheels extends StatelessWidget {
  const _Wheels({required this.view, required this.units, required this.onTap});

  final TpmsView view;
  final UnitSystem units;
  final void Function(TyrePosition) onTap;

  Widget _tile(TyrePosition p) {
    final t = view.tyre(p) ?? Tyre(position: p, state: TyreState.unknown);
    return _TyreTile(tyre: t, live: view.live, units: units, onTap: () => onTap(p));
  }

  Widget _axle(TyrePosition a, TyrePosition b) => Expanded(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: _tile(a)),
          const SizedBox(width: kGap),
          Expanded(child: _tile(b)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: Panel(
          title: 'Truck',
          padding: const EdgeInsets.all(8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _axle(TyrePosition.truckLf, TyrePosition.truckRf),
            const SizedBox(height: kGap),
            _axle(TyrePosition.truckLr, TyrePosition.truckRr),
            const SizedBox(height: kGap),
            SizedBox(height: kMinTouch, child: _tile(TyrePosition.truckSpare)),
          ]),
        ),
      ),
      const SizedBox(width: kGap),
      Expanded(
        child: Panel(
          title: 'Trailer',
          padding: const EdgeInsets.all(8),
          child: view.trailerHitched
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _axle(TyrePosition.trailerFl, TyrePosition.trailerFr),
                  const SizedBox(height: kGap),
                  _axle(TyrePosition.trailerRl, TyrePosition.trailerRr),
                ])
              : Center(
                  child: Text(
                    'No trailer hitched.\nIts tyres aren\'t shown or alerted on.',
                    key: const ValueKey('tyres-no-trailer'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: p.textDim),
                  ),
                ),
        ),
      ),
    ]);
  }
}

/// The colour a tyre's state is drawn in.
Color tyreColor(TyreState s, Palette p) => switch (s) {
      TyreState.low || TyreState.fastLeak || TyreState.hot => p.critical,
      TyreState.high => p.advisory,
      TyreState.ok => p.ok,
      _ => p.stale,
    };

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

class _TyreTile extends StatelessWidget {
  const _TyreTile({required this.tyre, required this.live, required this.units, required this.onTap});

  final Tyre tyre;

  /// The service is reached: otherwise nothing here is current.
  final bool live;
  final UnitSystem units;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final t = tyre;
    final r = t.reading;
    final current = live && t.isCurrent;
    final state = live ? t.state : TyreState.unknown;
    final color = current ? tyreColor(state, p) : p.stale;
    final spare = t.position == TyrePosition.truckSpare;
    final pressure = r == null ? null : formatTyrePressure(r.pressureKpa, units);
    final label = [
      t.position.label,
      ?pressure,
      live ? tyreStateLabel(state) : 'NO SERVICE',
      if (r != null) '${formatAge(r.age)} old',
    ].join(', ');
    final status = Pill(live ? tyreStateLabel(state) : 'NO SERVICE', color: color);
    final age = r == null ? '' : '${formatAge(r.age)} ago';
    final value = Text(
      pressure ?? '—',
      key: ValueKey('tyre-value-${t.position.name}'),
      maxLines: 1,
      style: TextStyle(
        fontSize: spare ? 20 : 30,
        fontWeight: FontWeight.w800,
        fontFeatures: tabular,
        color: current ? p.text : p.textDim,
      ),
    );
    return TapTarget(
      key: ValueKey('tyre-${t.position.name}'),
      label: label,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Stack(children: [
        if (r != null && !current) Positioned.fill(child: StaleHatch(color: p.stale)),
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border(left: BorderSide(color: color, width: 5)),
            ),
            padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
            child: spare
                ? Row(children: [
                    Text('Spare', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.textDim)),
                    const SizedBox(width: 10),
                    Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: value)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(r == null ? _empty(t) : age,
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: p.textDim)),
                    ),
                    status,
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(t.position.short,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.textDim)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(fit: BoxFit.scaleDown, child: status),
                        ),
                      ),
                    ]),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(fit: BoxFit.scaleDown, child: value),
                      ),
                    ),
                    Text(
                      r == null
                          ? _empty(t)
                          : [
                              if (r.temperatureC != null) formatTyreTemperature(r.temperatureC!, units),
                              age,
                            ].join(' · '),
                      key: ValueKey('tyre-line-${t.position.name}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontFeatures: tabular, color: p.textDim),
                    ),
                  ]),
          ),
        ),
      ]),
    );
  }

  static String _empty(Tyre t) => switch (t.state) {
        TyreState.noSensor => 'Tap to add',
        TyreState.waiting => 'Not heard yet',
        _ => '',
      };
}

/// Puts a heard sensor on [position], or takes its sensor off. Lists the
/// sensors no wheel has, strongest first, and devices heard that can't be
/// read (the bench capture's first question, ADR-0057).
class _BindPanel extends StatelessWidget {
  const _BindPanel({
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

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final current = view.tyre(position)?.sensorId ?? '';
    Widget row(String key, String semantics, Widget child, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: kGap),
          child: SizedBox(
            height: kMinTouch,
            child: TapTarget(key: ValueKey(key), label: semantics, onTap: onTap, child: child),
          ),
        );
    return Panel(
      padding: const EdgeInsets.all(8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(
              current.isEmpty ? 'Sensor for ${position.label}' : '${position.label}: $current',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          SizedBox(
            width: 120,
            height: kMinTouch,
            child: TapTarget(
              key: const ValueKey('tyres-bind-cancel'),
              label: 'Cancel',
              onTap: onCancel,
              child: const Text('Cancel', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
        const SizedBox(height: kGap),
        Expanded(
          child: ListView(children: [
            if (current.isNotEmpty)
              row('tyres-unbind', 'Take the sensor off ${position.label}',
                  Text('Take sensor $current off this wheel',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.advisory)),
                  () => onPick('')),
            if (view.heard.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No sensor heard that isn\'t already on a wheel. Bring the sensor near, or let '
                  'air out of its tyre a little: sensors send more often when the pressure changes.',
                  key: const ValueKey('tyres-none-heard'),
                  style: TextStyle(fontSize: 15, color: p.textDim),
                ),
              ),
            for (final h in view.heard)
              row(
                'tyres-heard-${h.sensorId}',
                'Put sensor ${h.label.isEmpty ? h.sensorId : h.label} on ${position.label}',
                Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(h.label.isEmpty ? h.sensorId : '${h.label}  ·  ${h.sensorId}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(
                          [
                            h.reading.family,
                            if (h.reading.rssiDbm != 0) '${h.reading.rssiDbm} dBm',
                            '${formatAge(h.reading.age)} ago',
                          ].join(' · '),
                          maxLines: 1,
                          style: TextStyle(fontSize: 13, color: p.textDim),
                        ),
                      ],
                    ),
                  ),
                  Text(formatTyrePressure(h.reading.pressureKpa, units),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, fontFeatures: tabular)),
                ]),
                () => onPick(h.sensorId),
              ),
            for (final u in view.unsupported)
              Padding(
                padding: const EdgeInsets.only(bottom: kGap),
                child: Text(
                  'Heard but can\'t be read: ${u.address}, ${u.family}: ${u.detail}',
                  key: ValueKey('tyres-unsupported-${u.address}'),
                  style: TextStyle(fontSize: 13, color: p.advisory),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}
