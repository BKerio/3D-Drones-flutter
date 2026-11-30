import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Screenshot/QA hook. Only compiled in with `--dart-define=FARMLY_DEMO=true`.
///
/// Web URL parameters:
///   screen=home|select|preflight|flight|report
///   kind=sparrow|kestrel|condor   t=seconds into the screen
///   view=follow|camera|map|spray   insets=1 (fake iPhone 17 Pro Max safe areas)
///   farm=kiambu|uasinGishu|nakuru|transNzoia   landAt=s   sprayAt=s
abstract final class Demo {
  static const enabled = bool.fromEnvironment('FARMLY_DEMO');

  static Map<String, String> get _q => enabled && kIsWeb ? Uri.base.queryParameters : const {};

  static String? get screen => _q['screen'];
  static String get kind => _q['kind'] ?? 'condor';
  static double get t => double.tryParse(_q['t'] ?? '') ?? 0;
  static String get view => _q['view'] ?? 'follow';
  static String? get farm => _q['farm'];

  /// Press Land now / switch the sprayer on at these flight times.
  static double? get landAt => double.tryParse(_q['landAt'] ?? '');
  static double? get sprayAt => double.tryParse(_q['sprayAt'] ?? '');
  static bool get fakeInsets => _q['insets'] == '1';

  /// Wraps [child] with fake device insets when asked to.
  static Widget wrap(BuildContext context, Widget child) {
    if (!fakeInsets) return child;
    final mq = MediaQuery.of(context);
    const pad = EdgeInsets.only(top: 59, bottom: 34);
    return MediaQuery(data: mq.copyWith(padding: pad, viewPadding: pad), child: child);
  }
}
