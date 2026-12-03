import 'package:flutter/material.dart';

enum DroneKind { sparrow, kestrel, condor }

@immutable
class DroneSpec {
  const DroneSpec({
    required this.kind,
    required this.name,
    required this.role,
    required this.description,
    required this.flightMinutes,
    required this.topSpeedKmh,
    required this.cameraMp,
    required this.rotors,
    required this.accent,
    required this.accentSoft,
    required this.tankLitres,
    required this.flowLpm,
    required this.sprayWidth,
  });

  final DroneKind kind;
  final String name;
  final String role;
  final String description;
  final int flightMinutes;
  final int topSpeedKmh;
  final int cameraMp;
  final int rotors;
  final Color accent;
  final Color accentSoft;

  /// Spray system: tank size, pump flow and swath width (m).
  final double tankLitres;
  final double flowLpm;
  final double sprayWidth;

  /// Minutes of flight left at [batteryPct] percent.
  int minutesAt(double batteryPct) => (flightMinutes * batteryPct / 100).floor();
}

const droneCatalog = <DroneSpec>[
  DroneSpec(
    kind: DroneKind.sparrow,
    name: 'Sparrow S4',
    role: 'Light',
    description: 'Light and nimble for quick field checks',
    flightMinutes: 28,
    topSpeedKmh: 58,
    cameraMp: 20,
    rotors: 4,
    accent: Color(0xFF5DBB8C),
    accentSoft: Color(0xFFE2F2E8),
    tankLitres: 2,
    flowLpm: 0.8,
    sprayWidth: 2.5,
  ),uu
  DroneSpec(
    kind: DroneKind.kestrel,
    name: 'Kestrel H6',
    role: 'Balanced',
    description: 'Six rotors and a multispectral eye',
    flightMinutes: 38,
    topSpeedKmh: 64,
    cameraMp: 48,
    rotors: 6,
    accent: Color(0xFFE39A5C),
    accentSoft: Color(0xFFFBEBDD),
    tankLitres: 10,
    flowLpm: 1.8,
    sprayWidth: 4,
  ),
  DroneSpec(
    kind: DroneKind.condor,
    name: 'Condor X8',
    role: 'Big farms',
    description: 'Heavy lifter that maps big farms in one go',
    flightMinutes: 45,
    topSpeedKmh: 50,
    cameraMp: 61,
    rotors: 8,
    accent: Color(0xFF6E93CF),
    accentSoft: Color(0xFFE3EAF6),
    tankLitres: 20,
    flowLpm: 3,
    sprayWidth: 5.5,
  ),
];
