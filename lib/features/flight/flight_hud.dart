import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/farm_widgets.dart';
import 'farm_profiles.dart';
import 'flight_models.dart';
import 'flight_sim.dart';

BoxDecoration hudCard(BuildContext context, {double radius = 20, double alpha = 0.96}) => BoxDecoration(
      color: context.farm.surface.withValues(alpha: alpha),
      borderRadius: BorderRadius.circular(radius.r),
      boxShadow: softShadow(context, blur: 16, y: 4, k: 0.7),
    );

IconData _phaseIcon(FlightPhase p) => switch (p) {
      FlightPhase.takeoff => Icons.flight_takeoff_rounded,
      FlightPhase.explore => Icons.grid_view_rounded,
      FlightPhase.scan => Icons.center_focus_weak_rounded,
      FlightPhase.spray => Icons.grain_rounded,
      FlightPhase.water => Icons.water_drop_outlined,
      FlightPhase.returnHome => Icons.home_outlined,
      FlightPhase.landing => Icons.flight_land_rounded,
      FlightPhase.landed => Icons.check_rounded,
    };

/// Top card: phase icon, title, subtitle, percent and the 7-step progress bar.
class MissionCard extends StatelessWidget {
  const MissionCard({super.key, required this.sim});

  final FlightSim sim;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final pct = (sim.phaseProgress * 100).round();
    return Container(
      height: 64.h,
      decoration: hudCard(context),
      padding: EdgeInsets.fromLTRB(10.w, 0, 15.w, 0),
      child: Row(
        children: [
          Container(
            width: 40.r,
            height: 40.r,
            decoration: BoxDecoration(color: c.primarySoft.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(12.r)),
            alignment: Alignment.center,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: sim.phase == FlightPhase.explore
                  ? DroneGlyph(key: const ValueKey('drone'), size: 19.r, color: c.primaryInk.withValues(alpha: 0.75))
                  : Icon(_phaseIcon(sim.phase),
                      key: ValueKey(sim.phase), size: 20.r, color: c.primaryInk.withValues(alpha: 0.75)),
            ),
          ),
          SizedBox(width: 9.w),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        layoutBuilder: (cur, prev) => Stack(alignment: Alignment.centerLeft, children: [...prev, ?cur]),
                        child: Text(
                          sim.phaseTitle,
                          key: ValueKey(sim.phaseTitle),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.style(16.5, weight: FontWeight.w700, color: c.ink, height: 1.15),
                        ),
                      ),
                    ),
                    Text('$pct%',
                        style: AppText.style(14, weight: FontWeight.w700, color: c.primaryInk, height: 1.15)),
                  ],
                ),
                SizedBox(height: 2.h),
                Text(
                  sim.phaseSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.style(12.5, weight: FontWeight.w500, color: c.muted, height: 1.2),
                ),
                SizedBox(height: 6.h),
                _SegmentBar(index: sim.phaseIndex, progress: sim.phaseProgress),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentBar extends StatelessWidget {
  const _SegmentBar({required this.index, required this.progress});

  final int index;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Row(
      children: [
        for (var i = 0; i < missionPhases.length; i++) ...[
          if (i > 0) SizedBox(width: 4.w),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2.r),
              child: SizedBox(
                height: 3.6.h,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: c.track),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: i < index ? 1 : (i == index ? progress.clamp(0.0, 1.0) : 0),
                      child: ColoredBox(color: c.primary),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Follow / Camera / Map switcher.
class ViewTabs extends StatelessWidget {
  const ViewTabs({super.key, required this.value, required this.onChanged});

  final ViewMode value;
  final ValueChanged<ViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    Widget tab(ViewMode m, String label, Widget icon) {
      final sel = m == value;
      return Pressable(
        onTap: () => onChanged(m),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          height: 28.h,
          padding: EdgeInsets.symmetric(horizontal: 8.w),
          decoration: BoxDecoration(
            color: sel ? c.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(14.h),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconTheme(
                data: IconThemeData(size: 14.5.r, color: sel ? Colors.white.withValues(alpha: 0.85) : c.muted),
                child: icon,
              ),
              SizedBox(width: 4.w),
              Text(label,
                  style: AppText.style(12.5, weight: FontWeight.w600, color: sel ? Colors.white : c.inkSoft, height: 1)),
            ],
          ),
        ),
      );
    }

    return Container(
      height: 36.h,
      padding: EdgeInsets.all(4.h),
      decoration: hudCard(context, radius: 18, alpha: 0.94),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          tab(ViewMode.follow, 'Follow', Builder(builder: (ctx) {
            final ic = IconTheme.of(ctx);
            return DroneGlyph(size: ic.size! * 0.92, color: ic.color);
          })),
          tab(ViewMode.camera, 'Camera', const Icon(Icons.videocam_outlined)),
          tab(ViewMode.map, 'Map', const Icon(Icons.map_outlined)),
          tab(ViewMode.spray, 'Spray', const Icon(Icons.shower_outlined)),
        ],
      ),
    );
  }
}

class SpeedChip extends StatelessWidget {
  const SpeedChip({super.key, required this.multiplier, required this.onTap});

  final double multiplier;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 36.h,
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        decoration: hudCard(context, radius: 18, alpha: 0.94),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt_outlined, size: 17.r, color: c.inkSoft),
            SizedBox(width: 3.w),
            Text('${multiplier.round()}x',
                style: AppText.style(13.5, weight: FontWeight.w600, color: c.inkSoft, height: 1)),
          ],
        ),
      ),
    );
  }
}

Widget toastIcon(BuildContext context, ToastKind kind, {double size = 18}) {
  final c = context.farm;
  Widget circle(Color bg, IconData icon) => Container(
        width: size.r,
        height: size.r,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, size: size.r * 0.66, color: Colors.white),
      );
  return switch (kind) {
    ToastKind.ok => circle(c.primary, Icons.check_rounded),
    ToastKind.sparkle => Icon(Icons.auto_awesome_outlined, size: size.r, color: c.muted),
    ToastKind.scan => Icon(Icons.radar_rounded, size: size.r, color: c.muted),
    ToastKind.pest => Icon(Icons.warning_amber_rounded, size: size.r, color: c.pest),
    ToastKind.leaf => Icon(Icons.warning_amber_rounded, size: size.r, color: c.leaf),
    ToastKind.water => Icon(Icons.water_drop_outlined, size: size.r, color: c.water),
    ToastKind.spray => Icon(Icons.grain_rounded, size: size.r, color: c.primary),
    ToastKind.home => Icon(Icons.home_outlined, size: size.r, color: c.primary),
    ToastKind.land => Icon(Icons.flight_land_rounded, size: size.r, color: c.danger),
    ToastKind.battery => Icon(Icons.battery_alert_rounded, size: size.r, color: c.danger),
  };
}

/// "Title · message" pill under the view tabs.
class ToastPill extends StatelessWidget {
  const ToastPill({super.key, required this.toast});

  final FlightToast toast;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final warning = toast.kind == ToastKind.pest || toast.kind == ToastKind.leaf || toast.kind == ToastKind.water;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
      decoration: hudCard(context, radius: 24, alpha: 0.95),
      child: Row(
        mainAxisSize: warning ? MainAxisSize.min : MainAxisSize.max,
        children: [
          toastIcon(context, toast.kind),
          SizedBox(width: 9.w),
          Flexible(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: toast.title,
                    style: AppText.style(13.5, weight: FontWeight.w700, color: c.ink, height: 1.35)),
                TextSpan(
                    text: '  ·  ',
                    style: AppText.style(13, weight: FontWeight.w500, color: c.muted, height: 1.35)),
                TextSpan(
                    text: toast.message,
                    style: AppText.style(12.5, weight: FontWeight.w500, color: c.muted, height: 1.35)),
              ]),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class HintPill extends StatelessWidget {
  const HintPill({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.pan_tool_alt_outlined, size: 15.r, color: c.muted),
          SizedBox(width: 7.w),
          Text('Drag to look around  ·  pinch to zoom',
              style: AppText.style(12.5, weight: FontWeight.w500, color: c.inkSoft.withValues(alpha: 0.8))),
        ],
      ),
    );
  }
}

class ZoomControl extends StatelessWidget {
  const ZoomControl({super.key, required this.onIn, required this.onOut});

  final VoidCallback onIn;
  final VoidCallback onOut;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    Widget btn(IconData i, VoidCallback f) => Pressable(
          onTap: f,
          child: SizedBox(width: 40.r, height: 40.r, child: Icon(i, size: 21.r, color: c.inkSoft)),
        );
    return Container(
      decoration: hudCard(context, radius: 20, alpha: 0.94),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.add_rounded, onIn),
          Container(width: 16.r, height: 1, color: c.track),
          btn(Icons.remove_rounded, onOut),
        ],
      ),
    );
  }
}

/// Bottom card: status, issue counters, telemetry and the two actions.
class TelemetryCard extends StatelessWidget {
  const TelemetryCard({
    super.key,
    required this.sim,
    required this.onFly,
    required this.onLand,
  });

  final FlightSim sim;
  final VoidCallback onFly;
  final VoidCallback onLand;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final landing = sim.phase == FlightPhase.landing;
    final landed = sim.phase == FlightPhase.landed;
    final status = sim.manual
        ? "You're flying"
        : landed
            ? 'Landed safely'
            : landing
                ? 'Auto-pilot is landing'
                : 'Auto-pilot is flying';
    final dot = sim.manual ? c.amber : (landed ? c.primary : c.primaryInk.withValues(alpha: 0.85));
    final h = sim.height;
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 15.h),
      decoration: hudCard(context, radius: 24, alpha: 0.97),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 22.h,
            child: Row(
              children: [
                Container(width: 7.r, height: 7.r, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                SizedBox(width: 9.w),
                Text(status, style: AppText.style(14.5, weight: FontWeight.w700, color: c.ink)),
                const Spacer(),
                AnimatedOpacity(
                  opacity: sim.showBadges ? 1 : 0,
                  duration: const Duration(milliseconds: 300),
                  child: Row(
                    children: [
                      _Badge(icon: Icons.bug_report_outlined, count: sim.pests, color: c.pest, bg: c.pestSoft),
                      SizedBox(width: 5.w),
                      _Badge(icon: Icons.eco_outlined, count: sim.unhealthy, color: c.leaf, bg: c.leafSoft),
                      SizedBox(width: 5.w),
                      _Badge(icon: Icons.warning_amber_rounded, count: sim.water, color: c.water, bg: c.waterSoft),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 9.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Metric(
                icon: BatteryGlyph(level: sim.battery / 100),
                value: '${sim.battery.floor()}%',
                label: 'Battery',
              ),
              _Metric(
                icon: Icon(Icons.arrow_upward_rounded, size: 17.r, color: c.sky),
                value: h < 10 && sim.phase == FlightPhase.takeoff || h < 1
                    ? '${h.toStringAsFixed(1)} m'
                    : '${h.round()} m',
                label: 'Height',
              ),
              _Metric(
                icon: Icon(Icons.speed_rounded, size: 18.r, color: c.amber),
                value: '${sim.displayKmh.round()} km/h',
                label: 'Speed',
              ),
              _Metric(
                icon: SignalBars(level: (sim.gps / 18).clamp(0, 1), color: c.primaryInk, height: 12),
                value: '${sim.gps}',
                label: 'GPS',
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  label: sim.manual ? 'Auto-pilot' : 'Fly myself',
                  icon: sim.manual
                      ? Icon(Icons.auto_mode_rounded, size: 19.r, color: c.primaryInk)
                      : JoystickGlyph(size: 19.r, color: c.primaryInk),
                  fg: c.primaryInk,
                  bg: c.primarySoft,
                  enabled: sim.manual || sim.canFlyMyself,
                  onTap: onFly,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: _ActionButton(
                  label: 'Land now',
                  icon: Icon(Icons.flight_land_rounded, size: 19.r, color: c.danger),
                  fg: c.danger,
                  bg: c.dangerSoft,
                  enabled: sim.canLand,
                  onTap: onLand,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.count, required this.color, required this.bg});

  final IconData icon;
  final int count;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: 20.h,
      padding: EdgeInsets.symmetric(horizontal: 7.w),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10.h)),
      child: Row(
        children: [
          Icon(icon, size: 11.r, color: color),
          SizedBox(width: 3.w),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
            child: Text('$count',
                key: ValueKey(count), style: AppText.style(11.5, weight: FontWeight.w700, color: color, height: 1)),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.value, required this.label});

  final Widget icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        SizedBox(width: 6.w),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value, style: AppText.style(15, weight: FontWeight.w700, color: c.ink, height: 1.1)),
            Text(label, style: AppText.style(10.5, weight: FontWeight.w500, color: c.muted, height: 1.2)),
          ],
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.fg,
    required this.bg,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final Widget icon;
  final Color fg;
  final Color bg;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: enabled ? onTap : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: enabled ? 1 : 0.42,
        child: Container(
          height: 46.h,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(23.h)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              SizedBox(width: 8.w),
              Text(label, style: AppText.style(15, weight: FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Spray view panel: mix, tank, flow, area sprayed and the on/off switch.
class SprayPanel extends StatelessWidget {
  const SprayPanel({super.key, required this.sim});

  final FlightSim sim;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final on = sim.sprayOn;
    final live = sim.spraying;
    final status = sim.sprayStatus;
    final warn = status.startsWith('Too high') || status == 'Tank empty';
    final statusColor = live ? c.primary : (warn ? c.danger : c.muted);
    final tankFrac = (sim.tank / sim.spec.tankLitres).clamp(0.0, 1.0);
    return Container(
      padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 12.h),
      decoration: hudCard(context, radius: 22, alpha: 0.97),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 32.r,
                height: 32.r,
                decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(10.r)),
                child: Icon(Icons.shower_outlined, size: 17.r, color: c.primaryInk),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Spray system', style: AppText.style(14, weight: FontWeight.w700, color: c.ink, height: 1.2)),
                    Row(
                      children: [
                        if (live) ...[
                          _PulseDot(color: c.primary),
                          SizedBox(width: 5.w),
                        ],
                        Flexible(
                          child: Text(status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.style(11.5, weight: FontWeight.w600, color: statusColor, height: 1.3)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _MixToggle(value: sim.mix, onChanged: sim.setMix),
            ],
          ),
          SizedBox(height: 11.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${sim.tank.toStringAsFixed(1)} L',
                      style: AppText.style(15, weight: FontWeight.w700, color: c.ink, height: 1.1)),
                  SizedBox(height: 3.h),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: SizedBox(
                      width: 58.w,
                      height: 4.h,
                      child: Stack(children: [
                        ColoredBox(color: c.track, child: const SizedBox.expand()),
                        FractionallySizedBox(
                          widthFactor: tankFrac,
                          child: ColoredBox(color: tankFrac < 0.2 ? c.danger : c.sky),
                        ),
                      ]),
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text('Tank · ${sim.spec.tankLitres.round()} L',
                      style: AppText.style(10.5, color: c.muted, height: 1.2)),
                ],
              ),
              _SprayStat(value: '${(live ? sim.spec.flowLpm : 0).toStringAsFixed(1)} L/min', label: 'Flow'),
              _SprayStat(value: '${sim.spec.sprayWidth.toStringAsFixed(1)} m', label: 'Swath'),
              _SprayStat(
                value: sprayedAreaText(sim.sprayedAcres).replaceAll(' acres', ' ac'),
                label: 'Sprayed',
              ),
            ],
          ),
          SizedBox(height: 11.h),
          Pressable(
            onTap: (on || sim.canSpray) ? sim.toggleSpray : null,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 250),
              opacity: on || sim.canSpray ? 1 : 0.45,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 42.h,
                decoration: BoxDecoration(
                  color: on ? c.dangerSoft : c.primary,
                  borderRadius: BorderRadius.circular(21.h),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(on ? Icons.stop_circle_outlined : Icons.shower_outlined,
                        size: 18.r, color: on ? c.danger : Colors.white),
                    SizedBox(width: 8.w),
                    Text(on ? 'Stop spraying' : 'Start spraying',
                        style: AppText.style(14.5, weight: FontWeight.w600, color: on ? c.danger : Colors.white)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SprayStat extends StatelessWidget {
  const _SprayStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: AppText.style(14.5, weight: FontWeight.w700, color: c.ink, height: 1.1)),
        SizedBox(height: 9.h),
        Text(label, style: AppText.style(10.5, color: c.muted, height: 1.2)),
      ],
    );
  }
}

class _MixToggle extends StatelessWidget {
  const _MixToggle({required this.value, required this.onChanged});

  final SprayMix value;
  final ValueChanged<SprayMix> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    Widget seg(SprayMix m, String label, IconData icon) {
      final sel = m == value;
      return Pressable(
        onTap: () => onChanged(m),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 26.h,
          padding: EdgeInsets.symmetric(horizontal: 8.w),
          decoration: BoxDecoration(
            color: sel ? c.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(13.h),
            boxShadow: sel ? softShadow(context, blur: 6, y: 1, k: 0.6) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12.r, color: sel ? (m == SprayMix.pest ? c.pest : c.leaf) : c.muted),
              SizedBox(width: 3.w),
              Text(label,
                  style: AppText.style(11, weight: FontWeight.w600, color: sel ? c.ink : c.muted, height: 1)),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(2.5.r),
      decoration: BoxDecoration(color: c.chip, borderRadius: BorderRadius.circular(15.h)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          seg(SprayMix.pest, 'Pests', Icons.bug_report_outlined),
          seg(SprayMix.fungicide, 'Fungi', Icons.eco_outlined),
        ],
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
        child: Container(
          width: 7.r,
          height: 7.r,
          decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
        ),
      );
}

/// Landing guidance: stage, altitude, sink rate and offset from the H.
class LandingGuide extends StatelessWidget {
  const LandingGuide({super.key, required this.sim, required this.startHeight});

  final FlightSim sim;
  final double startHeight;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final landed = sim.phase == FlightPhase.landed;
    final stage = sim.landingStage;
    final h = sim.height;
    final sink = (-sim.vel.y).clamp(0.0, 9.9);
    final off = sim.padOffset;
    final onTarget = off < 0.4;
    final progress = landed ? 1.0 : (1 - h / math.max(startHeight, 0.1)).clamp(0.0, 1.0);
    final title = landed
        ? 'Touched down on the H'
        : switch (stage) {
            'approach' => 'Flying back to the helipad',
            'align' => 'Lining up over the H',
            'descend' => 'Descending slowly',
            _ => 'Touching down',
          };
    Widget metric(String v, String l, {Color? color}) => Column(
          children: [
            Text(v, style: AppText.style(14, weight: FontWeight.w700, color: color ?? c.ink, height: 1.1)),
            Text(l, style: AppText.style(10, color: c.muted, height: 1.2)),
          ],
        );
    return Container(
      padding: EdgeInsets.fromLTRB(12.w, 11.h, 14.w, 11.h),
      decoration: hudCard(context, radius: 20, alpha: 0.97),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 34.r,
                height: 34.r,
                decoration: BoxDecoration(
                  color: landed || onTarget ? c.primarySoft : c.dangerSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(landed ? Icons.check_rounded : Icons.flight_land_rounded,
                    size: 18.r, color: landed || onTarget ? c.primary : c.danger),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.style(13.5, weight: FontWeight.w700, color: c.ink, height: 1.2)),
                    Text(
                      landed
                          ? 'Rotors stopping · ${off.toStringAsFixed(1)} m from centre'
                          : (onTarget ? 'Centred over the H' : '${off.toStringAsFixed(1)} m from the H'),
                      style: AppText.style(11, weight: FontWeight.w500, color: onTarget || landed ? c.primaryInk : c.muted),
                    ),
                  ],
                ),
              ),
              metric('${h.toStringAsFixed(1)} m', 'Altitude'),
              SizedBox(width: 14.w),
              metric('${sink.toStringAsFixed(1)} m/s', 'Sink', color: sink > 2.2 ? c.danger : null),
            ],
          ),
          SizedBox(height: 9.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              height: 4.h,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: c.track),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: progress,
                    child: ColoredBox(color: c.primary),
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

/// Horizontal battery with a fill level.
class BatteryGlyph extends StatelessWidget {
  const BatteryGlyph({super.key, required this.level});

  final double level;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final fill = level < 0.2 ? c.danger : c.primary;
    return CustomPaint(size: Size(23.r, 12.r), painter: _BatteryPainter(level.clamp(0, 1), c.inkSoft, fill));
  }
}

class _BatteryPainter extends CustomPainter {
  _BatteryPainter(this.level, this.outline, this.fill);

  final double level;
  final Color outline;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTWH(0.8, 0.8, size.width - 3.6, size.height - 1.6);
    canvas.drawRRect(
        RRect.fromRectAndRadius(body, Radius.circular(size.height * 0.28)),
        Paint()
          ..color = outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(size.width - 2.4, size.height * 0.32, 2.2, size.height * 0.36), const Radius.circular(1)),
        Paint()..color = outline);
    final inner = body.deflate(2.2);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(inner.left, inner.top, math.max(1.5, inner.width * level), inner.height),
            Radius.circular(size.height * 0.14)),
        Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_BatteryPainter old) => old.level != level || old.fill != fill;
}

/// Joystick on a base, for "Fly myself".
class JoystickGlyph extends StatelessWidget {
  const JoystickGlyph({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _JoystickPainter(color));
}

class _JoystickPainter extends CustomPainter {
  _JoystickPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.12, s * 0.68, s * 0.76, s * 0.22), Radius.circular(s * 0.08)), p);
    canvas.drawLine(Offset(s * 0.5, s * 0.68), Offset(s * 0.5, s * 0.36), p);
    canvas.drawCircle(Offset(s * 0.5, s * 0.24), s * 0.13, p);
    canvas.drawLine(Offset(s * 0.27, s * 0.58), Offset(s * 0.36, s * 0.58), p);
  }

  @override
  bool shouldRepaint(_JoystickPainter old) => old.color != color;
}

/// Camera view overlay: corner brackets, crosshair and a recording line.
class CameraHud extends StatelessWidget {
  const CameraHud({super.key, required this.sim});

  final FlightSim sim;

  @override
  Widget build(BuildContext context) {
    final t = sim.flightTime;
    final mm = t.inMinutes.toString().padLeft(2, '0');
    final ss = (t.inSeconds % 60).toString().padLeft(2, '0');
    final style = AppText.style(10.5, weight: FontWeight.w600, color: Colors.white, letterSpacing: 1.1).copyWith(
      shadows: const [Shadow(color: Color(0x66000000), blurRadius: 4)],
    );
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _BracketsPainter())),
          Positioned(
            left: 12.w,
            right: 6.w,
            bottom: 14.h,
            child: Row(
              children: [
                Container(
                  width: 7.r,
                  height: 7.r,
                  decoration: BoxDecoration(
                    color: (sim.time * 2).floor().isEven ? const Color(0xFFFF4D4D) : const Color(0x99FF4D4D),
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: 5.w),
                Text('REC $mm:$ss', style: style),
                SizedBox(width: 14.w),
                Text('${sim.fpvZoom.toStringAsFixed(1)}x', style: style),
                SizedBox(width: 14.w),
                Text('TILT -32°', style: style),
                const Spacer(),
                Text('THERMAL + MULTISPECTRAL', style: style),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BracketsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    const l = 16.0;
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, l)
      ..lineTo(0, 0)
      ..lineTo(l, 0)
      ..moveTo(w - l, 0)
      ..lineTo(w, 0)
      ..lineTo(w, l)
      ..moveTo(w, h - l)
      ..lineTo(w, h)
      ..lineTo(w - l, h)
      ..moveTo(l, h)
      ..lineTo(0, h)
      ..lineTo(0, h - l);
    canvas.drawPath(path, p);
    final c = Offset(w / 2, h / 2);
    final cp = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..strokeWidth = 1.2;
    canvas.drawLine(c - const Offset(7, 0), c + const Offset(7, 0), cp);
    canvas.drawLine(c - const Offset(0, 7), c + const Offset(0, 7), cp);
  }

  @override
  bool shouldRepaint(_BracketsPainter old) => false;
}

/// Two on-screen sticks for manual flight.
class Joysticks extends StatelessWidget {
  const Joysticks({super.key, required this.sim});

  final FlightSim sim;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _Stick(label: 'Climb · Turn', onChanged: (o) => sim.leftStick = o),
        _Stick(label: 'Move', onChanged: (o) => sim.rightStick = o),
      ],
    );
  }
}

class _Stick extends StatefulWidget {
  const _Stick({required this.label, required this.onChanged});

  final String label;
  final ValueChanged<Offset> onChanged;

  @override
  State<_Stick> createState() => _StickState();
}

class _StickState extends State<_Stick> {
  Offset _knob = Offset.zero;

  void _set(Offset local, double radius) {
    var d = local - Offset(radius, radius);
    if (d.distance > radius * 0.62) d = d / d.distance * radius * 0.62;
    setState(() => _knob = d);
    widget.onChanged(Offset(d.dx / (radius * 0.62), -d.dy / (radius * 0.62)));
  }

  void _reset() {
    setState(() => _knob = Offset.zero);
    widget.onChanged(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final size = 116.r;
    final r = size / 2;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onPanStart: (d) => _set(d.localPosition, r),
          onPanUpdate: (d) => _set(d.localPosition, r),
          onPanEnd: (_) => _reset(),
          onPanCancel: _reset,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.26),
              border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.5),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(
                  offset: _knob,
                  child: Container(
                    width: 46.r,
                    height: 46.r,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3))],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 6.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(10)),
          child: Text(widget.label,
              style: AppText.style(11, weight: FontWeight.w600, color: Colors.white, height: 1.2)),
        ),
      ],
    );
  }
}
