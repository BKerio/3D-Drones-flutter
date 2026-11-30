import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../drones/drone_catalog.dart';
import 'farm_profiles.dart';

enum FlightPhase { takeoff, explore, scan, spray, water, returnHome, landing, landed }

/// Phases shown as segments in the mission progress bar.
const missionPhases = <FlightPhase>[
  FlightPhase.takeoff,
  FlightPhase.explore,
  FlightPhase.scan,
  FlightPhase.spray,
  FlightPhase.water,
  FlightPhase.returnHome,
  FlightPhase.landing,
];

enum ViewMode { follow, camera, map, spray }

enum FindingType { pest, unhealthy, water }

extension FindingTypeText on FindingType {
  String get label => switch (this) {
        FindingType.pest => 'Pest hotspot',
        FindingType.unhealthy => 'Unhealthy crop',
        FindingType.water => 'Dry patch',
      };
}

class Finding {
  Finding({
    required this.type,
    required this.name,
    required this.field,
    required this.center,
    required this.size,
    required this.advice,
    this.fungicide = false,
  });

  final FindingType type;

  /// What it is, e.g. "Fall armyworm".
  final String name;
  final String field;
  final Offset center;

  /// Diameter for round hotspots, extent for patches.
  final Size size;
  final String advice;

  /// Unhealthy crops a fungicide pass can treat.
  final bool fungicide;

  bool spotted = false;
  bool treated = false;
  double spottedAt = 0;

  /// Seconds the spray has covered this spot.
  double exposure = 0;

  /// 0..1 reveal animation driven by the sim.
  double reveal = 0;

  bool treatableBy(SprayMix mix) => switch (type) {
        FindingType.pest => mix == SprayMix.pest,
        FindingType.unhealthy => fungicide && mix == SprayMix.fungicide,
        FindingType.water => false,
      };

  String get treatedAdvice => switch (type) {
        FindingType.pest => 'Sprayed on this flight · check again in 7 days',
        FindingType.unhealthy => 'Fungicide applied · check again in 10 days',
        FindingType.water => advice,
      };
}

/// Sprayed area for people: square metres for spot jobs, acres otherwise.
String sprayedAreaText(double acres) {
  if (acres < 0.1) return '${(acres * 4046.86).round()} m²';
  return '${acres.toStringAsFixed(acres < 10 ? 2 : 1)} acres';
}

enum ToastKind { ok, sparkle, scan, pest, leaf, water, spray, home, land, battery }

@immutable
class FlightToast {
  const FlightToast(this.id, this.title, this.message, this.kind);

  final int id;
  final String title;
  final String message;
  final ToastKind kind;
}

class FlightReport {
  FlightReport({
    required this.spec,
    required this.profile,
    required this.seconds,
    required this.distanceM,
    required this.batteryStart,
    required this.batteryEnd,
    required this.findings,
    required this.scannedPct,
    required this.maxHeight,
    required this.trail,
    required this.completed,
    required this.sprayedAcres,
    required this.litresUsed,
  }) : at = DateTime.now();

  final DroneSpec spec;
  final FarmProfile profile;
  final double seconds;
  final double distanceM;
  final double batteryStart;
  final double batteryEnd;
  final List<Finding> findings;
  final double scannedPct;
  final double maxHeight;
  final List<Offset> trail;
  final bool completed;
  final double sprayedAcres;
  final double litresUsed;
  final DateTime at;

  int count(FindingType t) => findings.where((f) => f.type == t).length;
}

/// Keeps the latest flight around for the home screen.
class FarmStore {
  FarmStore._();

  static final FarmStore instance = FarmStore._();

  final ValueNotifier<FlightReport?> lastReport = ValueNotifier(null);
}
