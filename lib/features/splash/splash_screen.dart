import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/debug/demo.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/farm_widgets.dart';
import '../drones/choose_drone_screen.dart';
import '../drones/drone_catalog.dart';
import '../flight/farm_profiles.dart';
import '../flight/flight_models.dart';
import '../flight/flight_screen.dart';
import '../flight/flight_sim.dart';
import '../home/home_screen.dart';
import '../preflight/preflight_screen.dart';
import '../report/flight_report_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void initState() {
    super.initState();
    if (Demo.enabled && Demo.screen != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openDemo());
      return;
    }
    Future.delayed(const Duration(milliseconds: 1700), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(fadeRoute(const HomeScreen(), ms: 500));
    });
  }

  void _openDemo() {
    final spec = droneCatalog.firstWhere((d) => d.kind.name == Demo.kind, orElse: () => droneCatalog.last);
    final farm = FarmProfile.all.where((p) => p.county.name == Demo.farm);
    if (farm.isNotEmpty) FarmProfile.selected.value = farm.first;
    final nav = Navigator.of(context);
    Route<void> r(Widget w) => PageRouteBuilder(pageBuilder: (_, _, _) => w, transitionDuration: Duration.zero);
    nav.pushReplacement(r(const HomeScreen()));
    switch (Demo.screen) {
      case 'select':
        nav.push(r(ChooseDroneScreen(initial: spec.kind)));
      case 'preflight':
        nav.push(r(ChooseDroneScreen(initial: spec.kind)));
        nav.push(r(PreflightScreen(spec: spec, startAt: Demo.t)));
      case 'flight':
        nav.push(r(FlightScreen(
          spec: spec,
          battery: 64,
          warmup: Demo.t,
          landAt: Demo.landAt,
          sprayAt: Demo.sprayAt,
          initialView: ViewMode.values.firstWhere((v) => v.name == Demo.view, orElse: () => ViewMode.follow),
        )));
      case 'report':
        final sim = FlightSim(spec: spec, startBattery: 64);
        var guard = 0;
        while (!sim.finished && guard++ < 20000) {
          sim.tick(1 / 60);
        }
        FarmStore.instance.lastReport.value = sim.report();
        nav.push(r(FlightReportScreen(report: sim.report())));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final logo = CurvedAnimation(parent: _c, curve: const Interval(0, 0.6, curve: Curves.easeOutBack));
    final text = CurvedAnimation(parent: _c, curve: const Interval(0.3, 1, curve: Curves.easeOutCubic));
    return Scaffold(
      backgroundColor: c.bg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: Tween(begin: 0.6, end: 1.0).animate(logo),
              child: FadeTransition(opacity: logo, child: FarmlyMark(size: 78.r)),
            ),
            SizedBox(height: 18.h),
            FadeTransition(
              opacity: text,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(text),
                child: Column(
                  children: [
                    Text('Farmly', style: AppText.style(30, weight: FontWeight.w800, color: c.ink, letterSpacing: -0.6)),
                    SizedBox(height: 4.h),
                    Text('Your farm, from above', style: AppText.style(14, color: c.muted)),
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

/// App mark: a green tile with the drone glyph.
class FarmlyMark extends StatelessWidget {
  const FarmlyMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.primary,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [BoxShadow(color: c.primary.withValues(alpha: 0.28), blurRadius: size * 0.3, offset: Offset(0, size * 0.1))],
      ),
      alignment: Alignment.center,
      child: DroneGlyph(size: size * 0.52, color: Colors.white),
    );
  }
}
