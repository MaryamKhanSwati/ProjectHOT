import 'dart:convert';

import 'package:house_of_tutor/services/api_client.dart';

// The Admin's limits. The defaults are used only until the server answers;
// the server checks every value again.

const Map<String, num> defaultLimits = {
  'tutorsPerLtRoom': 3,
  'studentsPerGroup': 10,
  'attendanceAutoAcceptDays': 3,
  'maxRadiusKm': 50,
  'extendedFeeMultiplier': 2,
  'reminderLeadMinutes': 15,
};

Map<String, num> _limits = defaultLimits;

/// A limit as text-friendly number: 50 rather than 50.0.
num limitOf(String key) {
  final value = _limits[key] ?? defaultLimits[key]!;
  return value == value.roundToDouble() ? value.toInt() : value;
}

/// "DOUBLE" or "1.5 times", for the extended radius fee.
String get extendedFeeWords {
  final multiplier = limitOf('extendedFeeMultiplier');
  return multiplier == 2 ? 'DOUBLE' : '$multiplier times';
}

Future<void> loadLimits() async {
  try {
    final response = await ApiClient.get('/api/Auth/limits', auth: false);
    if (response.statusCode != 200) return;
    final data = jsonDecode(response.body);
    if (data is! Map) return;
    _limits = {
      for (final entry in defaultLimits.entries)
        entry.key: num.tryParse('${data[entry.key]}') ?? entry.value,
    };
  } catch (_) {
    // The last known limits will do.
  }
}
