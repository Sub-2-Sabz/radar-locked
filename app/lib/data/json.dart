/// Tolerant readers: the API returns some numbers as strings.
library;

int asInt(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
double asDouble(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
String asString(Object? v) => v == null ? '' : '$v';
bool asBool(Object? v) => v == true || v == 1;
Map<String, dynamic> asMap(Object? v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
List<Map<String, dynamic>> asRows(Object? v) => v is List ? v.map(asMap).toList() : <Map<String, dynamic>>[];
