import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/farm_widgets.dart';
import '../drones/choose_drone_screen.dart';
import '../flight/farm_layout.dart';
import '../flight/farm_map.dart';
import '../flight/flight_models.dart';
import '../report/flight_report_screen.dart';
import '../splash/splash_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Habari ya asubuhi';
    if (h < 17) return 'Habari ya mchana';
    return 'Habari ya jioni';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final mq = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: ValueListenableBuilder<FarmProfile>(
        valueListenable: FarmProfile.selected,
        builder: (context, farm, _) => ValueListenableBuilder<FlightReport?>(
          valueListenable: FarmStore.instance.lastReport,
          builder: (context, last, _) {
            final report = last?.profile.county == farm.county ? last : null;
            return Stack(
              children: [
                ListView(
                  padding: EdgeInsets.fromLTRB(20.w, mq.padding.top + 12.h, 20.w, mq.padding.bottom + 110.h),
                  children: [
                    Row(
                      children: [
                        FarmlyMark(size: 34.r),
                        SizedBox(width: 10.w),
                        Text('Farmly',
                            style: AppText.style(19, weight: FontWeight.w800, color: c.ink, letterSpacing: -0.4)),
                        const Spacer(),
                        ValueListenableBuilder<ThemeMode>(
                          valueListenable: ThemeController.instance,
                          builder: (context, mode, _) => CircleIconButton(
                            icon: mode == ThemeMode.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                            onTap: ThemeController.instance.toggle,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 22.h),
                    Text(_greeting(),
                        style: AppText.style(26, weight: FontWeight.w800, color: c.ink, letterSpacing: -0.6)),
                    SizedBox(height: 4.h),
                    Text('Pick a farm, then take to the skies.', style: AppText.style(14, color: c.muted)),
                    SizedBox(height: 16.h),
                    _CountyPicker(selected: farm),
                    SizedBox(height: 14.h),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: _FarmCard(key: ValueKey(farm.county), farm: farm, report: report),
                    ),
                    SizedBox(height: 14.h),
                    Row(
                      children: [
                        Expanded(
                          child: _Tile(
                            icon: farm.weather.sky.toLowerCase().contains('sun')
                                ? Icons.wb_sunny_outlined
                                : Icons.wb_cloudy_outlined,
                            tint: c.amber,
                            value: '${farm.weather.temp}°',
                            label: farm.weather.sky,
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: _Tile(
                              icon: Icons.air_rounded, tint: c.sky, value: '${farm.weather.wind} km/h', label: 'Wind'),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: _Tile(
                              icon: Icons.landscape_outlined,
                              tint: c.primary,
                              value: '${farm.acresText} ac',
                              label: farm.countyName),
                        ),
                      ],
                    ),
                    SizedBox(height: 22.h),
                    Text('Your fields', style: AppText.style(16, weight: FontWeight.w700, color: c.ink)),
                    SizedBox(height: 10.h),
                    Container(
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(20.r),
                        boxShadow: softShadow(context, k: 0.5),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < farm.fields.length; i++) ...[
                            if (i > 0)
                              Container(
                                  height: 1,
                                  margin: EdgeInsets.symmetric(horizontal: 16.w),
                                  color: c.track.withValues(alpha: 0.6)),
                            _FieldRow(farm: farm, field: farm.fields[i], report: report),
                          ],
                        ],
                      ),
                    ),
                    if (report != null) ...[
                      SizedBox(height: 22.h),
                      Text('Last flight', style: AppText.style(16, weight: FontWeight.w700, color: c.ink)),
                      SizedBox(height: 10.h),
                      _LastFlight(report: report),
                    ],
                  ],
                ),
                BottomFade(height: math.max(mq.padding.bottom, 12.0) + 90.h),
                Positioned(
                  left: 20.w,
                  right: 20.w,
                  bottom: math.max(mq.padding.bottom, 12.0) + 10.h,
                  child: PrimaryButton(
                    label: 'Fly over ${farm.farmName}',
                    leading: const DroneGlyph(size: 18, color: Colors.white),
                    onTap: () => Navigator.of(context).push(fadeRoute(const ChooseDroneScreen(), dy: 0.06)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CountyPicker extends StatelessWidget {
  const _CountyPicker({required this.selected});

  final FarmProfile selected;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return SizedBox(
      height: 38.h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: FarmProfile.all.length,
        separatorBuilder: (_, _) => SizedBox(width: 8.w),
        itemBuilder: (context, i) {
          final p = FarmProfile.all[i];
          final sel = p.county == selected.county;
          return Pressable(
            onTap: () => FarmProfile.selected.value = p,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: EdgeInsets.symmetric(horizontal: 14.w),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sel ? c.primary : c.surface,
                borderRadius: BorderRadius.circular(19.h),
                boxShadow: sel ? null : softShadow(context, blur: 10, y: 2, k: 0.45),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.place_outlined, size: 14.r, color: sel ? Colors.white.withValues(alpha: 0.85) : c.muted),
                  SizedBox(width: 5.w),
                  Text(p.countyName,
                      style: AppText.style(13, weight: FontWeight.w600, color: sel ? Colors.white : c.inkSoft)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FarmCard extends StatelessWidget {
  const _FarmCard({super.key, required this.farm, required this.report});

  final FarmProfile farm;
  final FlightReport? report;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: softShadow(context, k: 0.6),
      ),
      padding: EdgeInsets.all(8.r),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18.r),
            child: SizedBox(
              height: 168.h,
              child: LayoutBuilder(
                builder: (context, box) => CustomPaint(
                  size: box.biggest,
                  painter: FarmMapPainter(
                    pxPerMeter: box.maxWidth / 128,
                    center: const Offset(-10, 0),
                    profile: farm,
                    findings: report?.findings ?? const [],
                    trail: report?.trail ?? const [],
                    showChrome: false,
                    labelScale: 0.85,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(8.w, 12.h, 8.w, 6.h),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(farm.farmName, style: AppText.style(16, weight: FontWeight.w700, color: c.ink)),
                      SizedBox(height: 2.h),
                      Text('${farm.place} County', style: AppText.style(12.5, color: c.muted)),
                      SizedBox(height: 2.h),
                      Text(farm.blurb,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.style(11.5, color: c.muted, height: 1.35)),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(14.r)),
                  child: Row(
                    children: [
                      Container(
                          width: 7.r, height: 7.r, decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle)),
                      SizedBox(width: 6.w),
                      Text('Good to fly', style: AppText.style(12, weight: FontWeight.w600, color: c.primaryInk)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.tint, required this.value, required this.label});

  final IconData icon;
  final Color tint;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Container(
      padding: EdgeInsets.fromLTRB(12.w, 12.h, 10.w, 12.h),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: softShadow(context, k: 0.45),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18.r, color: tint),
          SizedBox(height: 8.h),
          Text(value, style: AppText.style(15, weight: FontWeight.w700, color: c.ink)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.style(11, color: c.muted)),
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.farm, required this.field, required this.report});

  final FarmProfile farm;
  final FarmField field;
  final FlightReport? report;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final found = report?.findings.where((f) => f.field == field.name).toList() ?? const [];
    final (text, fg, bg) = report == null
        ? ('Not scanned yet', c.muted, c.chip)
        : found.isEmpty
            ? ('Healthy', c.primaryInk, c.primarySoft)
            : found.every((f) => f.treated)
                ? ('Treated', c.primaryInk, c.primarySoft)
                : switch (found.firstWhere((f) => !f.treated).type) {
                    FindingType.pest => ('Pests', c.pest, c.pestSoft),
                    FindingType.unhealthy => ('Needs a look', c.leaf, c.leafSoft),
                    FindingType.water => ('Dry patch', c.water, c.waterSoft),
                  };
    final acres = FarmLayout.acres(farm, field);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      child: Row(
        children: [
          Container(
            width: 34.r,
            height: 34.r,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10.r), color: field.style.mapBase),
            child: CustomPaint(painter: _StripePainter(field.style.mapRow)),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(field.name, style: AppText.style(14, weight: FontWeight.w700, color: c.ink)),
                SizedBox(height: 2.h),
                Text(
                  found.isEmpty
                      ? '${field.style.label} · ${acres >= 10 ? acres.round() : acres.toStringAsFixed(1)} acres'
                      : found.map((f) => f.name).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.style(11.5, color: c.muted),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10.r)),
            child: Text(text, style: AppText.style(11, weight: FontWeight.w600, color: fg)),
          ),
        ],
      ),
    );
  }
}

class _StripePainter extends CustomPainter {
  _StripePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * 0.29)));
    final h = size.height / 7;
    for (var i = 0; i < 7; i += 2) {
      canvas.drawRect(Rect.fromLTWH(0, i * h + h * 0.15, size.width, h * 0.8), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_StripePainter old) => old.color != color;
}

class _LastFlight extends StatelessWidget {
  const _LastFlight({required this.report});

  final FlightReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final m = (report.seconds ~/ 60), s = (report.seconds % 60).round();
    return Pressable(
      onTap: () => Navigator.of(context).push(fadeRoute(FlightReportScreen(report: report, fromHome: true))),
      child: Container(
        padding: EdgeInsets.all(14.r),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: softShadow(context, k: 0.5),
        ),
        child: Row(
          children: [
            Container(
              width: 40.r,
              height: 40.r,
              decoration: BoxDecoration(color: report.spec.accentSoft, borderRadius: BorderRadius.circular(12.r)),
              alignment: Alignment.center,
              child: DroneGlyph(size: 19.r, color: report.spec.accent),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${report.spec.name} · ${report.profile.farmName}',
                      style: AppText.style(14, weight: FontWeight.w700, color: c.ink)),
                  SizedBox(height: 2.h),
                  Text('${m}m ${s}s · ${report.findings.length} findings · ${report.scannedPct.round()}% scanned',
                      style: AppText.style(11.5, color: c.muted)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.muted, size: 22.r),
          ],
        ),
      ),
    );
  }
}
