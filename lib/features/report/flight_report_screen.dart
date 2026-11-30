import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/farm_widgets.dart';
import '../flight/farm_map.dart';
import '../flight/flight_models.dart';

class FlightReportScreen extends StatelessWidget {
  const FlightReportScreen({super.key, required this.report, this.fromHome = false});

  final FlightReport report;
  final bool fromHome;

  void _done(BuildContext context) => Navigator.of(context).popUntil((r) => r.isFirst);

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final mq = MediaQuery.of(context);
    final m = report.seconds ~/ 60, s = (report.seconds % 60).round();
    final time = '$m:${s.toString().padLeft(2, '0')}';
    final km = report.distanceM >= 1000
        ? '${(report.distanceM / 1000).toStringAsFixed(2)} km'
        : '${report.distanceM.round()} m';
    return Scaffold(
      backgroundColor: c.bg,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(20.w, mq.padding.top + 10.h, 20.w, mq.padding.bottom + 96.h),
            children: [
              SizedBox(
                height: 52.h,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      child: CircleIconButton(
                        icon: fromHome ? Icons.arrow_back_rounded : Icons.close_rounded,
                        onTap: () => fromHome ? Navigator.of(context).maybePop() : _done(context),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 1.h,
                      child: Column(
                        children: [
                          Text('Flight report', style: AppText.style(16.5, weight: FontWeight.w700, color: c.ink, height: 1.2)),
                          SizedBox(height: 1.h),
                          Text('${report.profile.farmName} · ${report.spec.name} · $time',
                              style: AppText.style(11, weight: FontWeight.w500, color: c.muted, height: 1.3)),
                          SizedBox(height: 5.h),
                          const StepDots(index: 3),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 12.h),
              Container(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(24.r),
                  boxShadow: softShadow(context, k: 0.6),
                ),
                padding: EdgeInsets.all(8.r),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18.r),
                  child: SizedBox(
                    height: 220.h,
                    child: LayoutBuilder(
                      builder: (context, box) => CustomPaint(
                        size: box.biggest,
                        painter: FarmMapPainter(
                          pxPerMeter: box.maxWidth / 132,
                          center: const Offset(-8, 0),
                          profile: report.profile,
                          trail: report.trail,
                          findings: report.findings,
                          showChrome: false,
                          labelScale: 0.85,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 14.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                decoration: BoxDecoration(
                  color: report.completed ? c.primarySoft : c.leafSoft,
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Row(
                  children: [
                    Icon(report.completed ? Icons.verified_rounded : Icons.info_outline_rounded,
                        size: 18.r, color: report.completed ? c.primary : c.leaf),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Text(
                        report.completed
                            ? 'Mission complete · all of ${report.profile.farmName} was scanned and the drone landed on the helipad.'
                            : 'Landed early on the helipad · ${report.scannedPct.round()}% of ${report.profile.farmName} was scanned.',
                        style: AppText.style(12.5, weight: FontWeight.w600, color: report.completed ? c.primaryInk : c.inkSoft, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 14.h),
              GridView.count(
                crossAxisCount: 2,
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10.h,
                crossAxisSpacing: 10.w,
                childAspectRatio: 2.15,
                children: [
                  _Stat(icon: Icons.center_focus_weak_rounded, tint: c.primary, value: '${report.scannedPct.round()}%', label: 'Farm scanned'),
                  _Stat(icon: Icons.timer_outlined, tint: c.sky, value: time, label: 'Flight time'),
                  _Stat(icon: Icons.route_rounded, tint: c.amber, value: km, label: 'Distance flown'),
                  _Stat(
                    icon: Icons.battery_5_bar_rounded,
                    tint: c.primary,
                    value: '${report.batteryStart.round()}% → ${report.batteryEnd.round()}%',
                    label: 'Battery',
                  ),
                  _Stat(
                    icon: Icons.shower_outlined,
                    tint: c.sky,
                    value: sprayedAreaText(report.sprayedAcres),
                    label: 'Sprayed',
                  ),
                  _Stat(
                    icon: Icons.water_drop_outlined,
                    tint: c.water,
                    value: '${report.litresUsed.toStringAsFixed(1)} L',
                    label: 'Spray used',
                  ),
                ],
              ),
              SizedBox(height: 22.h),
              Row(
                children: [
                  Text('What we found', style: AppText.style(16, weight: FontWeight.w700, color: c.ink)),
                  const Spacer(),
                  Text('${report.findings.length} ${report.findings.length == 1 ? 'issue' : 'issues'}',
                      style: AppText.style(12.5, weight: FontWeight.w600, color: c.muted)),
                ],
              ),
              SizedBox(height: 10.h),
              Container(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(20.r),
                  boxShadow: softShadow(context, k: 0.5),
                ),
                child: report.findings.isEmpty
                    ? Padding(
                        padding: EdgeInsets.all(18.r),
                        child: Row(
                          children: [
                            const CheckBadge(size: 22),
                            SizedBox(width: 12.w),
                            Text('Every crop we saw looks healthy.', style: AppText.style(13.5, weight: FontWeight.w600, color: c.ink)),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < report.findings.length; i++) ...[
                            if (i > 0) Container(height: 1, margin: EdgeInsets.symmetric(horizontal: 16.w), color: c.track.withValues(alpha: 0.6)),
                            _FindingRow(finding: report.findings[i]),
                          ],
                        ],
                      ),
              ),
            ],
          ),
          BottomFade(height: math.max(mq.padding.bottom, 12.0) + 90.h),
          Positioned(
            left: 20.w,
            right: 20.w,
            bottom: math.max(mq.padding.bottom, 12.0) + 10.h,
            child: Row(
              children: [
                Expanded(
                  child: Pressable(
                    onTap: () => fromHome ? Navigator.of(context).maybePop() : Navigator.of(context).pop(),
                    child: Container(
                      height: 50.h,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(25.h)),
                      child: Text(fromHome ? 'Back' : 'Fly again',
                          style: AppText.style(15, weight: FontWeight.w600, color: c.primaryInk)),
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(child: PrimaryButton(label: 'Done', onTap: () => _done(context))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.tint, required this.value, required this.label});

  final IconData icon;
  final Color tint;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: softShadow(context, k: 0.45),
      ),
      child: Row(
        children: [
          Container(
            width: 34.r,
            height: 34.r,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11.r)),
            child: Icon(icon, size: 18.r, color: tint),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, style: AppText.style(15, weight: FontWeight.w700, color: c.ink)),
                ),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.style(11, color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FindingRow extends StatelessWidget {
  const _FindingRow({required this.finding});

  final Finding finding;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final (icon, fg, bg) = switch (finding.type) {
      FindingType.pest => (Icons.bug_report_outlined, c.pest, c.pestSoft),
      FindingType.unhealthy => (Icons.eco_outlined, c.leaf, c.leafSoft),
      FindingType.water => (Icons.water_drop_outlined, c.water, c.waterSoft),
    };
    final (status, sFg, sBg) = finding.treated
        ? ('Treated', c.primaryInk, c.primarySoft)
        : switch (finding.type) {
            FindingType.pest => ('Spray soon', c.pest, c.pestSoft),
            FindingType.unhealthy => ('Check soon', c.leaf, c.leafSoft),
            FindingType.water => ('Water', c.water, c.waterSoft),
          };
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      child: Row(
        children: [
          Container(
            width: 36.r,
            height: 36.r,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, size: 18.r, color: fg),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${finding.name} · ${finding.field}',
                    style: AppText.style(13.5, weight: FontWeight.w700, color: c.ink)),
                SizedBox(height: 2.h),
                Text(finding.treated ? finding.treatedAdvice : finding.advice,
                    style: AppText.style(11.5, color: c.muted)),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
            decoration: BoxDecoration(color: sBg, borderRadius: BorderRadius.circular(10.r)),
            child: Text(status, style: AppText.style(11, weight: FontWeight.w600, color: sFg)),
          ),
        ],
      ),
    );
  }
}
