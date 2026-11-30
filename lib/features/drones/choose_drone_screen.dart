import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/farm_widgets.dart';
import '../preflight/preflight_screen.dart';
import 'drone_catalog.dart';
import 'drone_stage.dart';

class ChooseDroneScreen extends StatefulWidget {
  const ChooseDroneScreen({super.key, this.initial = DroneKind.sparrow});

  final DroneKind initial;

  @override
  State<ChooseDroneScreen> createState() => _ChooseDroneScreenState();
}

class _ChooseDroneScreenState extends State<ChooseDroneScreen> {
  late DroneSpec _spec = droneCatalog.firstWhere((d) => d.kind == widget.initial);

  void _continue() {
    Navigator.of(context).push(fadeRoute(PreflightScreen(spec: _spec), ms: 380, dy: 0.0));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    final mq = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: Column(
        children: [
          SizedBox(height: mq.padding.top + 10.h),
          SizedBox(
            height: 44.h,
            child: Stack(
              children: [
                Positioned(
                  left: 20.w,
                  top: 0,
                  child: CircleIconButton(icon: Icons.close_rounded, onTap: () => Navigator.of(context).maybePop()),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 6.h,
                  child: Column(
                    children: [
                      Text('Choose your drone',
                          style: AppText.style(16.5, weight: FontWeight.w600, color: c.ink, height: 1.2)),
                      SizedBox(height: 6.h),
                      const StepDots(index: 0),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: DroneShowcase(spec: _spec)),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, a) => FadeTransition(opacity: a, child: child),
            child: Column(
              key: ValueKey(_spec.kind),
              children: [
                Text(_spec.name, style: AppText.style(20.5, weight: FontWeight.w700, color: c.ink, height: 1.2)),
                SizedBox(height: 4.h),
                Text(_spec.description,
                    style: AppText.style(12.5, weight: FontWeight.w500, color: c.muted, height: 1.3)),
                SizedBox(height: 14.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20.w),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SpecChip(
                          icon: Transform.rotate(
                            angle: math.pi / 2,
                            child: Icon(Icons.battery_std_rounded, size: 13.r, color: const Color(0xFF6DAE86)),
                          ),
                          text: '${_spec.flightMinutes} min flight',
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: _SpecChip(
                          icon: Icon(Icons.speed_rounded, size: 13.r, color: const Color(0xFF7FA0D4)),
                          text: '${_spec.topSpeedKmh} km/h',
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: _SpecChip(
                          icon: Icon(Icons.camera_outlined, size: 13.r, color: const Color(0xFF9D90D8)),
                          text: '${_spec.cameraMp} MP camera',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 25.h),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w),
            child: Row(
              children: [
                for (var i = 0; i < droneCatalog.length; i++) ...[
                  if (i > 0) SizedBox(width: 16.w),
                  Expanded(
                    child: _DroneCard(
                      spec: droneCatalog[i],
                      selected: droneCatalog[i].kind == _spec.kind,
                      onTap: () => setState(() => _spec = droneCatalog[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 23.h),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w),
            child: PrimaryButton(
              label: 'Continue',
              trailing: const Icon(Icons.arrow_forward_rounded),
              onTap: _continue,
            ),
          ),
          SizedBox(height: math.max(mq.padding.bottom, 12.0) + 10.h),
        ],
      ),
    );
  }
}

class _SpecChip extends StatelessWidget {
  const _SpecChip({required this.icon, required this.text});

  final Widget icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Container(
      height: 26.h,
      decoration: BoxDecoration(color: c.chip, borderRadius: BorderRadius.circular(13.h)),
      padding: EdgeInsets.symmetric(horizontal: 6.w),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          SizedBox(width: 5.w),
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: AppText.style(11, weight: FontWeight.w600, color: c.inkSoft, height: 1)),
          ),
        ],
      ),
    );
  }
}

class _DroneCard extends StatelessWidget {
  const _DroneCard({required this.spec, required this.selected, required this.onTap});

  final DroneSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        height: 111.h,
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(
            color: selected ? c.primary.withValues(alpha: 0.18) : Colors.transparent,
            width: 1.2,
          ),
          boxShadow: softShadow(context, blur: 14, y: 4, k: selected ? 0.9 : 0.55),
        ),
        child: Stack(
          children: [
            Positioned(
              right: 9.w,
              top: 8.h,
              child: _Radio(selected: selected),
            ),
            Positioned.fill(
              child: Column(
                children: [
                  SizedBox(height: 19.h),
                  Container(
                    width: 32.r,
                    height: 32.r,
                    decoration: BoxDecoration(color: spec.accentSoft, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: DroneGlyph(size: 16.r, color: spec.accent),
                  ),
                  SizedBox(height: 15.h),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6.w),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(spec.name,
                          maxLines: 1,
                          style: AppText.style(12.5, weight: FontWeight.w700, color: c.ink, height: 1.2)),
                    ),
                  ),
                  SizedBox(height: 3.h),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(spec.role,
                        maxLines: 1, style: AppText.style(11, weight: FontWeight.w500, color: c.muted, height: 1.2)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 17.r,
      height: 17.r,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? c.primaryDeep : c.faint, width: selected ? 1.8 : 1.3),
      ),
      alignment: Alignment.center,
      child: AnimatedScale(
        scale: selected ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: Container(
          width: 8.5.r,
          height: 8.5.r,
          decoration: BoxDecoration(color: c.primaryDeep, shape: BoxShape.circle),
        ),
      ),
    );
  }
}
