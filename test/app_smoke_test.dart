import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mmoney/app.dart';
import 'package:mmoney/core/theme/app_theme.dart';
import 'package:mmoney/features/flight/farm_profiles.dart';

void main() {
  setUp(() {
    AppText.useGoogleFonts = false;
    FarmProfile.selected.value = FarmProfile.kiambu;
  });

  testWidgets('splash, county picker and into the drone picker', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const FarmlyApp());
    expect(find.text('Farmly'), findsWidgets);

    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Githunguri Farm'), findsOneWidget);
    expect(find.text('Tea Block'), findsOneWidget);

    await tester.ensureVisible(find.text('Nakuru'));
    await tester.pump();
    await tester.tap(find.text('Nakuru'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Njoro Farm'), findsOneWidget);
    expect(find.text('Rose Greenhouses'), findsOneWidget);
    expect(FarmProfile.selected.value.county, County.nakuru);

    await tester.tap(find.text('Fly over Njoro Farm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Choose your drone'), findsOneWidget);

    await tester.tap(find.text('Condor X8'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Heavy lifter that maps big farms in one go'), findsOneWidget);
    expect(find.text('45 min flight'), findsOneWidget);
  });
}
