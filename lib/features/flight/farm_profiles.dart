import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Kenyan farm profiles: one farm per county, all sharing the same field
/// grid (see `FarmLayout`) but with their own crops, scenery and problems.
enum County { kiambu, uasinGishu, nakuru, transNzoia }

enum Crop { tea, coffee, avocado, napier, wheat, maize, barley, potatoes, pyrethrum, roses, beans, sunflower }

/// How a crop is drawn.
enum CropForm { flat, tallRows, hedges, shrubs, orchard, lowRows, greenhouses }

enum TreeKind { round, pine, eucalyptus, acacia, banana }

enum Backdrop { hills, flat, escarpment, mountain }

enum Outbuilding { cowShed, silos, store, maizeCrib }

enum SprayMix { pest, fungicide }

extension SprayMixText on SprayMix {
  String get label => switch (this) {
        SprayMix.pest => 'Pest control',
        SprayMix.fungicide => 'Fungicide',
      };
}

@immutable
class CropStyle {
  const CropStyle({
    required this.label,
    required this.form,
    required this.soil,
    required this.side,
    required this.top,
    this.accent,
    this.height = 0,
    this.spacing = 1.6,
    this.width = 1.0,
    required this.mapBase,
    required this.mapRow,
    this.mapAccent,
  });

  final String label;
  final CropForm form;

  /// 3D colors (ARGB): ground under the crop, plant sides, plant tops, accent
  /// (tassels, flower heads).
  final int soil, side, top;
  final int? accent;
  final double height;
  final double spacing;
  final double width;
  final Color mapBase;
  final Color mapRow;
  final Color? mapAccent;

  /// Height overlays (scan swath, spray coverage) should float at.
  double get overlayHeight => switch (form) {
        CropForm.orchard || CropForm.flat => 0.05,
        _ => height,
      };

  static const styles = <Crop, CropStyle>{
    Crop.tea: CropStyle(
      label: 'Tea',
      form: CropForm.hedges,
      soil: 0xFF6F4330,
      side: 0xFF3E8E33,
      top: 0xFF6CC44B,
      height: 1.0,
      spacing: 1.7,
      width: 1.4,
      mapBase: Color(0xFF4F8A35),
      mapRow: Color(0xFF79C55A),
    ),
    Crop.coffee: CropStyle(
      label: 'Coffee',
      form: CropForm.shrubs,
      soil: 0xFF8A4E32,
      side: 0xFF2C672A,
      top: 0xFF3F8436,
      accent: 0xFFB8322A,
      height: 1.9,
      spacing: 2.7,
      width: 1.7,
      mapBase: Color(0xFF8E5537),
      mapRow: Color(0xFF2F6E2C),
    ),
    Crop.avocado: CropStyle(
      label: 'Hass avocado',
      form: CropForm.orchard,
      soil: 0xFF6FA94F,
      side: 0xFF2E6A2C,
      top: 0xFF468239,
      height: 4.6,
      spacing: 6.2,
      mapBase: Color(0xFF78AE58),
      mapRow: Color(0xFF2F6A2C),
    ),
    Crop.napier: CropStyle(
      label: 'Napier grass',
      form: CropForm.tallRows,
      soil: 0xFF7E5338,
      side: 0xFF5C9C39,
      top: 0xFF88C24C,
      height: 2.4,
      spacing: 1.5,
      width: 1.05,
      mapBase: Color(0xFF5E9437),
      mapRow: Color(0xFF8DC75A),
    ),
    Crop.wheat: CropStyle(
      label: 'Wheat',
      form: CropForm.flat,
      soil: 0xFFC2A548,
      side: 0xFFC2A548,
      top: 0xFFDCC166,
      mapBase: Color(0xFFC9AE52),
      mapRow: Color(0xFFE2CB72),
    ),
    Crop.barley: CropStyle(
      label: 'Barley',
      form: CropForm.flat,
      soil: 0xFFB2AE5E,
      side: 0xFFB2AE5E,
      top: 0xFFD0CB7E,
      mapBase: Color(0xFFBAB565),
      mapRow: Color(0xFFD8D189),
    ),
    Crop.maize: CropStyle(
      label: 'Maize',
      form: CropForm.tallRows,
      soil: 0xFF8C5236,
      side: 0xFF4A8833,
      top: 0xFF6EA845,
      accent: 0xFFCDB860,
      height: 2.3,
      spacing: 1.6,
      width: 0.95,
      mapBase: Color(0xFF8C5236),
      mapRow: Color(0xFF5E9A3E),
    ),
    Crop.potatoes: CropStyle(
      label: 'Potatoes',
      form: CropForm.lowRows,
      soil: 0xFF5C4030,
      side: 0xFF3A7832,
      top: 0xFF4F9440,
      height: 0.5,
      spacing: 1.1,
      width: 0.78,
      mapBase: Color(0xFF5C4030),
      mapRow: Color(0xFF4F9440),
    ),
    Crop.pyrethrum: CropStyle(
      label: 'Pyrethrum',
      form: CropForm.lowRows,
      soil: 0xFF6E5038,
      side: 0xFF4E8A3E,
      top: 0xFF6AA552,
      accent: 0xFFF6F3E8,
      height: 0.6,
      spacing: 1.25,
      width: 0.85,
      mapBase: Color(0xFF6E5038),
      mapRow: Color(0xFF7FB060),
      mapAccent: Color(0xFFF6F3E8),
    ),
    Crop.roses: CropStyle(
      label: 'Roses',
      form: CropForm.greenhouses,
      soil: 0xFFB9A98E,
      side: 0xFFDDE6E9,
      top: 0xFFEEF3F4,
      accent: 0xFFB5C1C7,
      height: 3.4,
      spacing: 6.0,
      mapBase: Color(0xFFB9A98E),
      mapRow: Color(0xFFE6EDEF),
    ),
    Crop.beans: CropStyle(
      label: 'Beans',
      form: CropForm.lowRows,
      soil: 0xFF94543A,
      side: 0xFF5B9A3B,
      top: 0xFF84BE57,
      height: 0.45,
      spacing: 0.95,
      width: 0.62,
      mapBase: Color(0xFF94543A),
      mapRow: Color(0xFF84BE57),
    ),
    Crop.sunflower: CropStyle(
      label: 'Sunflower',
      form: CropForm.tallRows,
      soil: 0xFF7E5236,
      side: 0xFF4E8B36,
      top: 0xFF679C3D,
      accent: 0xFFF2C21E,
      height: 2.0,
      spacing: 1.5,
      width: 0.9,
      mapBase: Color(0xFF5F9440),
      mapRow: Color(0xFFE8C02A),
    ),
  };
}

class FarmField {
  const FarmField({required this.name, required this.crop, required this.rect});

  final String name;
  final Crop crop;
  final Rect rect; // left/right = x, top/bottom = z

  CropStyle get style => CropStyle.styles[crop]!;
}

/// Which problem shows up where. Slots are fixed by the scan route:
/// 0 = pest (NW), 1 = unhealthy (NW), 2 = water (NE), 3 = pest (SE), 4 = unhealthy (SW).
@immutable
class FindingSpec {
  const FindingSpec(this.name, this.advice, {this.fungicide = false});

  final String name;
  final String advice;

  /// Unhealthy crops a fungicide pass can treat.
  final bool fungicide;
}

@immutable
class FarmWeather {
  const FarmWeather(this.temp, this.sky, this.wind);

  final int temp;
  final String sky;
  final int wind;
}

class FarmProfile {
  const FarmProfile({
    required this.county,
    required this.countyName,
    required this.farmName,
    required this.place,
    required this.blurb,
    required this.fields,
    required this.acresPerField,
    required this.grass,
    required this.grassLight,
    required this.grassDark,
    required this.margin,
    required this.soil,
    required this.mapGrass,
    required this.mapMargin,
    required this.mapSoil,
    required this.hills,
    required this.backdrop,
    required this.trees,
    required this.lake,
    required this.waterName,
    required this.roof,
    required this.mapRoof,
    required this.extra,
    required this.findings,
    required this.weather,
  });

  final County county;
  final String countyName;
  final String farmName;
  final String place;
  final String blurb;

  /// NW, NE, SW, SE.
  final List<FarmField> fields;
  final double acresPerField;
  final int grass, grassLight, grassDark, margin;

  /// Path colour (red murram in most counties).
  final int soil;
  final Color mapGrass, mapMargin, mapSoil;

  /// Height (m) of the rolling hills outside the farm.
  final double hills;
  final Backdrop backdrop;
  final Map<TreeKind, double> trees;

  /// A soda lake with flamingos instead of a farm dam.
  final bool lake;
  final String waterName;
  final int roof;
  final Color mapRoof;
  final Outbuilding extra;
  final List<FindingSpec> findings;
  final FarmWeather weather;

  double get acres => acresPerField * fields.length;

  String get acresText => acres >= 10 ? acres.round().toString() : acres.toStringAsFixed(1);

  static final ValueNotifier<FarmProfile> selected = ValueNotifier(kiambu);

  static FarmProfile get current => selected.value;

  static const all = [kiambu, uasinGishu, nakuru, transNzoia];

  static const _nw = Rect.fromLTRB(-33, -26, -3, -3);
  static const _ne = Rect.fromLTRB(3, -26, 33, -3);
  static const _sw = Rect.fromLTRB(-33, 3, -3, 26);
  static const _se = Rect.fromLTRB(3, 3, 33, 26);

  static const kiambu = FarmProfile(
    county: County.kiambu,
    countyName: 'Kiambu',
    farmName: 'Githunguri Farm',
    place: 'Githunguri, Kiambu',
    blurb: 'Tea, coffee and dairy on the green highland ridges',
    fields: [
      FarmField(name: 'Tea Block', crop: Crop.tea, rect: _nw),
      FarmField(name: 'Coffee Estate', crop: Crop.coffee, rect: _ne),
      FarmField(name: 'Napier Plot', crop: Crop.napier, rect: _sw),
      FarmField(name: 'Hass Avocado', crop: Crop.avocado, rect: _se),
    ],
    acresPerField: 1.25,
    grass: 0xFF6FB656,
    grassLight: 0xFF80C463,
    grassDark: 0xFF5FA64A,
    margin: 0xFF86C46A,
    soil: 0xFFB0603C,
    mapGrass: Color(0xFF8CC572),
    mapMargin: Color(0xFFA6D38A),
    mapSoil: Color(0xFFC07A52),
    hills: 22,
    backdrop: Backdrop.hills,
    trees: {TreeKind.round: 0.32, TreeKind.eucalyptus: 0.26, TreeKind.banana: 0.22, TreeKind.pine: 0.2},
    lake: false,
    waterName: 'the farm dam',
    roof: 0xFF8E2F2A,
    mapRoof: Color(0xFF9A3A33),
    extra: Outbuilding.cowShed,
    findings: [
      FindingSpec('Red spider mite', 'Mites under the tea leaves · sprayed on this flight'),
      FindingSpec('Yellowing tea', 'Pale new flush · top-dress with NPK 25:5:5'),
      FindingSpec('Dry patch', 'Coffee under moisture stress · water within 2 days'),
      FindingSpec('Avocado thrips', 'Scarring on young fruit · sprayed on this flight'),
      FindingSpec('Napier stunt', 'Stunted, yellow napier · uproot and replant clean canes'),
    ],
    weather: FarmWeather(19, 'Cloudy', 8),
  );

  static const uasinGishu = FarmProfile(
    county: County.uasinGishu,
    countyName: 'Uasin Gishu',
    farmName: 'Moiben Farm',
    place: 'Moiben, Uasin Gishu',
    blurb: 'Maize and wheat on the wide Eldoret plateau',
    fields: [
      FarmField(name: 'Wheat North', crop: Crop.wheat, rect: _nw),
      FarmField(name: 'Maize East', crop: Crop.maize, rect: _ne),
      FarmField(name: 'Barley', crop: Crop.barley, rect: _sw),
      FarmField(name: 'Maize South', crop: Crop.maize, rect: _se),
    ],
    acresPerField: 60,
    grass: 0xFF86BA5C,
    grassLight: 0xFF97C76A,
    grassDark: 0xFF76AC50,
    margin: 0xFF9CCA74,
    soil: 0xFFAE5E3A,
    mapGrass: Color(0xFF9CC877),
    mapMargin: Color(0xFFB4D78E),
    mapSoil: Color(0xFFBF7A55),
    hills: 5,
    backdrop: Backdrop.flat,
    trees: {TreeKind.eucalyptus: 0.45, TreeKind.pine: 0.4, TreeKind.round: 0.15},
    lake: false,
    waterName: 'the farm dam',
    roof: 0xFF2F6E4A,
    mapRoof: Color(0xFF3A7A55),
    extra: Outbuilding.silos,
    findings: [
      FindingSpec('Russian wheat aphid', 'Aphid colony on the leaves · sprayed on this flight'),
      FindingSpec('Wheat stem rust', 'Rust pustules on the stems · spray fungicide this week',
          fungicide: true),
      FindingSpec('Dry patch', 'Maize under moisture stress · check the furrows'),
      FindingSpec('Fall armyworm', 'Larvae in the maize funnels · sprayed on this flight'),
      FindingSpec('Net blotch', 'Brown blotches on barley · spray fungicide', fungicide: true),
    ],
    weather: FarmWeather(18, 'Sunny', 14),
  );

  static const nakuru = FarmProfile(
    county: County.nakuru,
    countyName: 'Nakuru',
    farmName: 'Njoro Farm',
    place: 'Njoro, Nakuru',
    blurb: 'Wheat, potatoes, pyrethrum and roses in the Rift Valley',
    fields: [
      FarmField(name: 'Wheat Field', crop: Crop.wheat, rect: _nw),
      FarmField(name: 'Potato Plot', crop: Crop.potatoes, rect: _ne),
      FarmField(name: 'Pyrethrum', crop: Crop.pyrethrum, rect: _sw),
      FarmField(name: 'Rose Greenhouses', crop: Crop.roses, rect: _se),
    ],
    acresPerField: 12,
    grass: 0xFF97B862,
    grassLight: 0xFFA8C470,
    grassDark: 0xFF86A955,
    margin: 0xFFAFCB7E,
    soil: 0xFFB98E5E,
    mapGrass: Color(0xFFA9C47A),
    mapMargin: Color(0xFFBDD392),
    mapSoil: Color(0xFFCBA57A),
    hills: 7,
    backdrop: Backdrop.escarpment,
    trees: {TreeKind.acacia: 0.55, TreeKind.round: 0.25, TreeKind.pine: 0.2},
    lake: true,
    waterName: 'the lake shore',
    roof: 0xFF2F5E8E,
    mapRoof: Color(0xFF3A6A9A),
    extra: Outbuilding.store,
    findings: [
      FindingSpec('Wheat aphids', 'Aphids on the ears · sprayed on this flight'),
      FindingSpec('Yellow rust', 'Rust stripes on flag leaves · spray fungicide', fungicide: true),
      FindingSpec('Dry ridges', 'Potato ridges drying out · irrigate tonight'),
      FindingSpec('Spider mites', 'Mites on the roses · sprayed on this flight'),
      FindingSpec('Root rot', 'Wilting pyrethrum · improve drainage'),
    ],
    weather: FarmWeather(23, 'Hazy sun', 11),
  );

  static const transNzoia = FarmProfile(
    county: County.transNzoia,
    countyName: 'Trans Nzoia',
    farmName: 'Kitale Farm',
    place: 'Kitale, Trans Nzoia',
    blurb: 'Maize, beans and sunflower below Mt Elgon',
    fields: [
      FarmField(name: 'Maize North', crop: Crop.maize, rect: _nw),
      FarmField(name: 'Beans', crop: Crop.beans, rect: _ne),
      FarmField(name: 'Sunflower', crop: Crop.sunflower, rect: _sw),
      FarmField(name: 'Maize South', crop: Crop.maize, rect: _se),
    ],
    acresPerField: 25,
    grass: 0xFF72B758,
    grassLight: 0xFF83C466,
    grassDark: 0xFF63A84C,
    margin: 0xFF8AC66E,
    soil: 0xFFAD5A35,
    mapGrass: Color(0xFF8DC674),
    mapMargin: Color(0xFFA7D38B),
    mapSoil: Color(0xFFBD744E),
    hills: 9,
    backdrop: Backdrop.mountain,
    trees: {TreeKind.pine: 0.45, TreeKind.eucalyptus: 0.35, TreeKind.round: 0.2},
    lake: false,
    waterName: 'the farm dam',
    roof: 0xFFA8AFB4,
    mapRoof: Color(0xFF9EA6AB),
    extra: Outbuilding.maizeCrib,
    findings: [
      FindingSpec('Fall armyworm', 'Larvae in the maize funnels · sprayed on this flight'),
      FindingSpec('Maize lethal necrosis', 'Yellow, drying plants · uproot and burn them'),
      FindingSpec('Dry patch', 'Wilting beans · water within 2 days'),
      FindingSpec('Maize stalk borer', 'Borer holes in the stems · sprayed on this flight'),
      FindingSpec('Leaf blight', 'Brown spots on sunflower leaves · spray fungicide', fungicide: true),
    ],
    weather: FarmWeather(21, 'Partly cloudy', 10),
  );
}
