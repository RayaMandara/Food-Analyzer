import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/nutrition.dart';

/// A product from Open Food Facts, with nutrition **per 100 g**.
class OffProduct {
  const OffProduct({
    required this.barcode,
    required this.name,
    required this.per100g,
    this.servingG,
  });

  final String barcode;
  final String name;
  final Nutrition per100g;
  final double? servingG;
}

/// Injectable HTTP GET seam (testable without network).
typedef HttpGet = Future<http.Response> Function(Uri url);

/// Open Food Facts public API (no key required).
class OpenFoodFacts {
  OpenFoodFacts({HttpGet? get}) : _get = get ?? _defaultGet;

  final HttpGet _get;

  static Future<http.Response> _defaultGet(Uri url) => http.get(url);

  static const _base = 'https://world.openfoodfacts.org';

  /// Fetches a product by barcode; null when not found.
  Future<OffProduct?> fetchByBarcode(String barcode) async {
    final url = Uri.parse('$_base/api/v2/product/$barcode.json');
    final res = await _get(url);
    if (res.statusCode != 200) return null;
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    if (json['status'] != 1) return null; // 0 = product not found
    final product = json['product'] as Map<String, dynamic>?;
    if (product == null) return null;
    return _parse(barcode, product);
  }

  /// Searches by product name; returns up to [limit] matches.
  Future<List<OffProduct>> search(String query, {int limit = 10}) async {
    final url = Uri.parse(
      '$_base/cgi/search.pl'
      '?search_terms=${Uri.encodeComponent(query)}'
      '&search_simple=1&action=process&json=1&page_size=$limit',
    );
    final res = await _get(url);
    if (res.statusCode != 200) return [];
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final products = json['products'] as List<dynamic>? ?? [];
    final out = <OffProduct>[];
    for (final p in products) {
      if (p is! Map<String, dynamic>) continue;
      final barcode = (p['code'] ?? p['barcode'] ?? '') as String;
      if (barcode.isEmpty) continue;
      final parsed = _parse(barcode, p);
      if (parsed != null) out.add(parsed);
    }
    return out;
  }

  OffProduct? _parse(String barcode, Map<String, dynamic> product) {
    final name = (product['product_name'] ??
            product['product_name_en'] ??
            product['generic_name'] ??
            '') as String;
    if (name.isEmpty) return null;

    final nutriments =
        (product['nutriments'] as Map<String, dynamic>?) ?? const {};
    double numAt(String key) => (nutriments[key] as num?)?.toDouble() ?? 0;

    final per100g = Nutrition(
      calories: numAt('energy-kcal_100g'),
      proteinG: numAt('proteins_100g'),
      carbsG: numAt('carbohydrates_100g'),
      fatG: numAt('fat_100g'),
      fiberG: numAt('fiber_100g'),
      sugarG: numAt('sugars_100g'),
      sodiumMg: numAt('sodium_100g') * 1000, // OFF sodium is in g → mg
    );

    final serving = (product['serving_quantity'] as num?)?.toDouble();

    return OffProduct(
      barcode: barcode,
      name: name,
      per100g: per100g,
      servingG: serving != null && serving > 0 ? serving : null,
    );
  }
}
