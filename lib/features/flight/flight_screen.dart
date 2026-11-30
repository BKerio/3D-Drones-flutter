import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/render3d/renderer.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/farm_widgets.dart';
import '../drones/drone_catalog.dart';
import '../report/flight_report_screen.dart';
import 'farm_map.dart';
import 'flight_hud.dart';
import 'flight_models.dart';
import 'flight_scene.dart';
import 'flight_sim.dart';

class FlightScreen extends StatefulWidget {
  const FlightScreen({
    super.key,
    required this.spec,
    required this.battery,
    this.warmup = 0,
    this.initialView = ViewMode.follow,
    this.landAt,
    this.sprayAt,
  });

  final DroneSpec spec;
  final double battery;

  /// Seconds of flight to simulate before the first frame (QA screenshots).
  final double warmup;
  final ViewMode initialView;

  /// QA only: press Land now / switch on the sprayer at these sim times.
  final double? landAt;
  final double? sprayAt;

  @override
  State<FlightScreen> createState() => _FlightScreenState();
}

class _FlightScreenState extends State<FlightScreen> with SingleTickerProviderStateMixin {
  late final FlightSim _sim = FlightSim(spec: widget.spec, startBattery: widget.battery);
  final _renderer = Renderer3D();
  final _cache = FlightSceneCache();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _leaving = false;
  double _pinchBase = 1;
  Offset _mapPan = Offset.zero;

  @override
  void initState() {
    super.initState();
    var landed = false, sprayed = false;
    for (var i = 0; i < (widget.warmup * 60).round(); i++) {
      if (!sprayed && widget.sprayAt != null && _sim.time >= widget.sprayAt!) {
        sprayed = true;
        _sim.toggleSpray();
      }
      if (!landed && widget.landAt != null && _sim.time >= widget.landAt!) {
        landed = true;
        _sim.landNow();
      }
      _sim.tick(1 / 60);
      _sim.updateCamera(1 / 60);
    }
    _sim.view = widget.initialView;
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _sim.tick(dt);
    _sim.updateCamera(dt);
    if (_sim.finished && !_leaving) {
      _leaving = true;
      final report = _sim.report();
      FarmStore.instance.lastReport.value = report;
      Future.delayed(const Duration(milliseconds: 250), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(fadeRoute(FlightReportScreen(report: report), ms: 520));
      });
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _sim.dispose();
    super.dispose();
  }

  Future<void> _confirmClose() async {
    if (_sim.phase == FlightPhase.landed) return;
    final land = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const _EndFlightSheet(),
    );
    if (land == true) {
      if (_sim.canLand) {
        _sim.landNow();
      } else if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final top = mq.padding.top + 8.h;
    final bottom = mq.padding.bottom + 6.h;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmClose();
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFBEDDCB),
          body: ListenableBuilder(
            listenable: _sim,
            builder: (context, _) {
              final view = _sim.view;
              final landing = _sim.phase == FlightPhase.landing || _sim.phase == FlightPhase.landed;
              return Stack(
                children: [
                  // 3D view or map.
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onScaleStart: (_) => _pinchBase = 1,
                      onScaleUpdate: (d) {
                        if (d.pointerCount >= 2) {
                          _sim.pinch(d.scale / _pinchBase);
                          _pinchBase = d.scale;
                        } else if (view == ViewMode.map) {
                          setState(() => _mapPan += d.focalPointDelta);
                        } else {
                          _sim.orbit(d.focalPointDelta.dx, d.focalPointDelta.dy);
                        }
                      },
                      child: view == ViewMode.map
                          ? _MapLayer(sim: _sim, pan: _mapPan)
                          : RepaintBoundary(
                              child: CustomPaint(
                                painter: FlightScenePainter(_sim, _renderer, _cache),
                                size: Size.infinite,
                              ),
                            ),
                    ),
                  ),
                  if (view == ViewMode.camera)
                    Positioned(
                      left: 17.w,
                      right: 16.w,
                      top: top + 117.h,
                      bottom: bottom + 232.h,
                      child: CameraHud(sim: _sim),
                    ),
                  // Top row: close + mission card.
                  Positioned(
                    left: 12.w,
                    right: 12.w,
                    top: top,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: 0.h),
                          child: CircleIconButton(icon: Icons.close_rounded, onTap: _confirmClose),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(child: MissionCard(sim: _sim)),
                      ],
                    ),
                  ),
                  // Tabs + speed.
                  Positioned(
                    left: 12.w,
                    right: 12.w,
                    top: top + 74.h,
                    child: Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: ViewTabs(
                              value: view,
                              onChanged: (v) {
                                if (v == ViewMode.map) _mapPan = Offset.zero;
                                _sim.setView(v);
                              },
                            ),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        SpeedChip(multiplier: _sim.speedMul, onTap: _sim.cycleSpeed),
                      ],
                    ),
                  ),
                  // Toast.
                  Positioned(
                    left: 12.w,
                    right: 12.w,
                    top: top + 122.h,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 320),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, -0.15), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      ),
                      child: _sim.toast == null
                          ? const SizedBox(key: ValueKey('none'), width: double.infinity)
                          : Align(
                              key: ValueKey(_sim.toast!.id),
                              alignment: Alignment.center,
                              child: ToastPill(toast: _sim.toast!),
                            ),
                    ),
                  ),
                  // Takeoff hint.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: top + 222.h,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _sim.hintVisible ? 1 : 0,
                        duration: const Duration(milliseconds: 350),
                        child: const Center(child: HintPill()),
                      ),
                    ),
                  ),
                  // Zoom.
                  Positioned(
                    right: 12.w,
                    top: top + 212.h,
                    child: ZoomControl(onIn: _sim.zoomIn, onOut: _sim.zoomOut),
                  ),
                  // Joysticks while flying manually.
                  Positioned(
                    left: 18.w,
                    right: 18.w,
                    bottom: bottom + 160.h,
                    child: IgnorePointer(
                      ignoring: !_sim.manual,
                      child: AnimatedOpacity(
                        opacity: _sim.manual ? 1 : 0,
                        duration: const Duration(milliseconds: 250),
                        child: Joysticks(sim: _sim),
                      ),
                    ),
                  ),
                  // Spray controls (Spray view) or landing guidance.
                  Positioned(
                    left: 12.w,
                    right: 12.w,
                    bottom: bottom + 150.h,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, 0.12), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      ),
                      child: landing
                          ? LandingGuide(key: const ValueKey('land'), sim: _sim, startHeight: _sim.landingFrom)
                          : view == ViewMode.spray && !_sim.manual
                              ? SprayPanel(key: const ValueKey('spray'), sim: _sim)
                              : const SizedBox(key: ValueKey('none'), width: double.infinity),
                    ),
                  ),
                  // Telemetry.
                  Positioned(
                    left: 12.w,
                    right: 12.w,
                    bottom: bottom,
                    child: TelemetryCard(
                      sim: _sim,
                      onFly: () => _sim.manual ? _sim.resumeAutopilot() : _sim.takeControls(),
                      onLand: _sim.landNow,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MapLayer extends StatelessWidget {
  const _MapLayer({required this.sim, required this.pan});

  final FlightSim sim;
  final Offset pan;

  @override
  Widget build(BuildContext context) {
    final ppm = 3.54.w * sim.mapZoom;
    final plan = <Offset>[];
    final yaw = sim.yaw;
    // Short dashed hint of where the drone is heading.
    for (var i = 1; i <= 6; i++) {
      final d = i * 4.0;
      plan.add(Offset(sim.pos.x - d * _sin(yaw), sim.pos.z - d * _cos(yaw)));
    }
    plan.insert(0, Offset(sim.pos.x, sim.pos.z));
    return LayoutBuilder(builder: (context, box) {
      final bottomChrome = MediaQuery.of(context).padding.bottom + 160.h;
      return Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: FarmMapPainter(
                pxPerMeter: ppm,
                center: Offset(-8 - pan.dx / ppm, -pan.dy / ppm),
                profile: sim.profile,
                sprayStrips: sim.sprayStrips,
                sprayWidth: sim.spec.sprayWidth,
                trail: sim.trail,
                findings: sim.findings,
                drone: Offset(sim.pos.x, sim.pos.z),
                heading: yaw,
                plan: plan,
                showChrome: false,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomChrome,
            height: 70,
            child: CustomPaint(
              painter: _MapChrome(ppm),
            ),
          ),
        ],
      );
    });
  }

  static double _sin(double a) => math.sin(a);
  static double _cos(double a) => math.cos(a);
}

/// Scale bar + compass drawn just above the telemetry card.
class _MapChrome extends CustomPainter {
  _MapChrome(this.ppm);

  final double ppm;

  @override
  void paint(Canvas canvas, Size size) {
    FarmMapPainter(pxPerMeter: ppm, center: Offset.zero).paintChrome(canvas, size);
  }

  @override
  bool shouldRepaint(_MapChrome old) => old.ppm != ppm;
}

class _EndFlightSheet extends StatelessWidget {
  const _EndFlightSheet();

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return SafeArea(
      top: false,
      child: Container(
        margin: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.h),
        padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 16.h),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(26.r)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('End this flight?', style: AppText.style(18, weight: FontWeight.w700, color: c.ink)),
            SizedBox(height: 6.h),
            Text('The drone will fly back, line up over the H and land slowly on the helipad.',
                style: AppText.style(13, color: c.muted, height: 1.4)),
            SizedBox(height: 18.h),
            Row(
              children: [
                Expanded(
                  child: Pressable(
                    onTap: () => Navigator.pop(context, false),
                    child: Container(
                      height: 46.h,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(23.h)),
                      child: Text('Keep flying',
                          style: AppText.style(15, weight: FontWeight.w600, color: c.primaryInk)),
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Pressable(
                    onTap: () => Navigator.pop(context, true),
                    child: Container(
                      height: 46.h,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: c.dangerSoft, borderRadius: BorderRadius.circular(23.h)),
                      child: Text('Land & end', style: AppText.style(15, weight: FontWeight.w600, color: c.danger)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
