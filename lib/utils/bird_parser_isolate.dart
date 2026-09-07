import 'dart:convert';

// Top-level function required by `compute` to parse a JSON string into a Map.
List<dynamic> parseItemsFromJsonString(String body) {
  final decoded = jsonDecode(body) as Map<String, dynamic>;
  final List<dynamic> items = decoded['items'] as List<dynamic>;
  return [items, decoded['nextCursor']];
}
