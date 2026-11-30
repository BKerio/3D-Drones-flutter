import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/farm_widgets.dart';
import '../drones/drone_catalog.dart';
import '../drones/drone_stage.dart';
import '../flight/flight_screen.dart';

enum _Check { waiting, running, done }

class PreflightScreen extends StatefulWidget {
  const PreflightScreen({super.key, required this.spec, this.battery = 64, this.startAt = 0});

  final DroneSpec spec;
  final double battery;

  /// Seconds into the check timeline to start at (QA screenshots).
  final double startAt;

  @override
  State<PreflightScreen> createState() => _PreflightScreenState();
}

class _PreflightScreenState extends State<PreflightScreen> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late double _t = widget.startAt;
  Duration _last = Duration.zero;
  late double _battery = widget.battery;
  double? _chargeFrom;
  double _chargeT = 0;
  double _launch = 0;
  bool _launching = false;

  // Timeline (seconds since the screen opened).
  static const _batteryDone = 0.6;
  static const _rotorsStart = 0.6;
  static const _rotorsOneByOne = 1.3;
  static const _rotorsDone = 1.9;
  static const _gpsDone = 3.0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) {
      final dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
      _last = e;
      setState(() {
        _t += dt;
        if (_chargeFrom != null && _chargeT < 1) {
          _chargeT = math.min(1, _chargeT + dt / 0.9);
          _battery = _chargeFrom! + (100 - _chargeFrom!) * Curves.easeInOut.transform(_chargeT);
        }
        if (_launching) _launch = math.min(1, _launch + dt / 0.55);
      });
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  _Check get _batteryState => _t < _batteryDone ? _Check.running : _Check.done;
  _Check get _rotorState =>
      _t < _rotorsStart ? _Check.waiting : (_t < _rotorsDone ? _Check.running : _Check.done);
  _Check get _gpsState => _t < _rotorsDone ? _Check.waiting : (_t < _gpsDone ? _Check.running : _Check.done);
  bool get _ready => _gpsState == _Check.done;

  List<double> get _rotorTargets {
    final n = widget.spec.rotors;
    if (_launching) return List.filled(n, 1);
    if (_t < _rotorsStart || _t >= _rotorsDone) return List.filled(n, 0);
    if (_t < _rotorsOneByOne) {
      final k = ((_t - _rotorsStart) / (_rotorsOneByOne - _rotorsStart) * n).floor().clamp(0, n - 1);
      return [for (var i = 0; i < n; i++) i == k ? 0.75 : (i < k ? 0.25 : 0)];
    }
    return List.filled(n, 0.8);
  }

  String get _rotorText {
    final n = widget.spec.rotors;
    if (_rotorState == _Check.waiting) return 'Waiting';
    if (_rotorState == _Check.done) return '$n rotors spinning smoothly';
    if (_t < _rotorsOneByOne) {
      final k = ((_t - _rotorsStart) / (_rotorsOneByOne - _rotorsStart) * n).floor().clamp(0, n - 1) + 1;
      return 'Testing rotor $k of $n';
    }
    return 'All $n rotors together';
  }

  int get _satellites {
    if (_gpsState == _Check.done) return 15;
    return 8 + ((_t - _rotorsDone) / (_gpsDone - _rotorsDone) * 7).floor().clamp(0, 6);
  }

  void _charge() {
    if (_chargeFrom != null || _battery >= 100) return;
    setState(() {
      _chargeFrom = _battery;
      _chargeT = 0;
    });
  }

  Future<void> _takeOff() async {
    if (!_ready || _launching) return;
    setState(() => _launching = true);
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      fadeRoute(FlightScreen(spec: widget.spec, battery: _battery), ms: 560, dy: 0, scale: 1.04),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final mq = MediaQuery.of(context);
    final s = widget.spec;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.skyTop, Color.lerp(c.skyTop, c.sageBottom, 0.55)!, c.sageBottom],
            stops: const [0, 0.55, 1],
          ),
        ),
        child: Column(
          children: [
            SizedBox(height: mq.padding.top + 10.h),
            SizedBox(
              height: 52.h,
              child: Stack(
                children: [
                  Positioned(
                    left: 20.w,
                    top: 0,
                    child: CircleIconButton(
                        icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 1.h,
                    child: Column(
                      children: [
                        Text('Pre-flight check',
                            style: AppText.style(16.5, weight: FontWeight.w700, color: c.ink, height: 1.2)),
                        SizedBox(height: 1.h),
                        Text(s.name, style: AppText.style(11, weight: FontWeight.w500, color: c.muted, height: 1.3)),
                        SizedBox(height: 5.h),
                        const StepDots(index: 1),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PadStage(spec: s, rotors: _rotorTargets, launch: _launch),
            ),
            Container(
              margin: EdgeInsets.symmetric(horizontal: 18.w),
              padding: EdgeInsets.symmetric(vertical: 4.h),
              decoration: BoxDecoration(
                color: c.surface.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(20.r),
                boxShadow: softShadow(context, blur: 18, y: 6, k: 0.6),
              ),
              child: Column(
                children: [
                  _CheckRow(
                    icon: Transform.rotate(angle: math.pi / 2, child: const Icon(Icons.battery_std_rounded)),
                    title: 'Battery',
                    subtitle: _batteryState == _Check.running
                        ? 'Reading the cells'
                        : '${_battery.round()}% · ${s.minutesAt(_battery)} min flight',
                    state: _batteryState,
                    trailing: _batteryState == _Check.done && _battery < 99.5
                        ? _ChargeChip(onTap: _charge, charging: _chargeFrom != null)
                        : null,
                  ),
                  _divider(c),
                  _CheckRow(
                    icon: const Icon(Icons.toys_outlined),
                    title: 'Propellers',
                    subtitle: _rotorText,
                    state: _rotorState,
                  ),
                  _divider(c),
                  _CheckRow(
                    icon: const Icon(Icons.gps_fixed_rounded),
                    title: 'GPS',
                    subtitle: _gpsState == _Check.waiting
                        ? 'Waiting'
                        : (_gpsState == _Check.done ? 'Locked · $_satellites satellites' : 'Searching… $_satellites satellites'),
                    subtitleTrailing: _gpsState == _Check.waiting
                        ? null
                        : SignalBars(level: (_satellites - 6) / 9, color: c.inkSoft, height: 9),
                    state: _gpsState,
                  ),
                ],
              ),
            ),
            SizedBox(height: 14.h),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Text(
                _ready ? 'All checks passed. Ready to fly.' : 'Running checks…',
                key: ValueKey(_ready),
                style: AppText.style(12, weight: FontWeight.w500, color: c.muted),
              ),
            ),
            SizedBox(height: 12.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 18.w),
              child: PrimaryButton(
                label: _ready ? 'Take off' : 'Checking…',
                leading: const Icon(Icons.flight_takeoff_rounded),
                enabled: _ready,
                onTap: _takeOff,
              ),
            ),
            SizedBox(height: math.max(mq.padding.bottom, 12.0) + 10.h),
          ],
        ),
      ),
    );
  }

  Widget _divider(FarmColors c) =>
      Container(height: 1, margin: EdgeInsets.symmetric(horizontal: 16.w), color: c.track.withValues(alpha: 0.6));
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.state,
    this.trailing,
    this.subtitleTrailing,
  });

  final Widget icon;
  final String title;
  final String subtitle;
  final _Check state;
  final Widget? trailing;
  final Widget? subtitleTrailing;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final dim = state == _Check.waiting;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: dim ? 0.45 : 1,
      child: SizedBox(
        height: 58.h,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14.w),
          child: Row(
            children: [
              Container(
                width: 32.r,
                height: 32.r,
                decoration: BoxDecoration(color: c.iconBox, borderRadius: BorderRadius.circular(10.r)),
                alignment: Alignment.center,
                child: IconTheme(data: IconThemeData(size: 16.r, color: c.muted), child: icon),
              ),
              SizedBox(width: 13.w),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.style(14, weight: FontWeight.w700, color: c.ink, height: 1.2)),
                    SizedBox(height: 2.h),
                    Row(
                      children: [
                        Flexible(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            layoutBuilder: (cur, prev) =>
                                Stack(alignment: Alignment.centerLeft, children: [...prev, ?cur]),
                            child: Text(
                              subtitle,
                              key: ValueKey(subtitle),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.style(11.5, weight: FontWeight.w500, color: c.muted, height: 1.2),
                            ),
                          ),
                        ),
                        if (subtitleTrailing != null) ...[SizedBox(width: 5.w), subtitleTrailing!],
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                child: trailing ??
                    switch (state) {
                      _Check.waiting => Container(
                          key: const ValueKey('wait'),
                          width: 9.r,
                          height: 9.r,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: c.faint, width: 1.2),
                          ),
                        ),
                      _Check.running => ArcSpinner(key: const ValueKey('run'), size: 15, color: c.muted),
                      _Check.done => const CheckBadge(key: ValueKey('done'), size: 20),
                    },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChargeChip extends StatelessWidget {
  const _ChargeChip({required this.onTap, required this.charging});

  final VoidCallback onTap;
  final bool charging;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Pressable(
      key: const ValueKey('charge'),
      onTap: charging ? null : onTap,
      child: Container(
        height: 24.h,
        padding: EdgeInsets.symmetric(horizontal: 9.w),
        decoration: BoxDecoration(color: c.primarySoft.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(12.h)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(charging ? Icons.bolt_rounded : Icons.electrical_services_rounded, size: 12.r, color: c.primaryInk),
            SizedBox(width: 4.w),
            Text(charging ? 'Charging…' : 'Charge to 100%',
                style: AppText.style(11, weight: FontWeight.w600, color: c.primaryInk, height: 1)),
          ],
        ),
      ),
    );
  }
}
