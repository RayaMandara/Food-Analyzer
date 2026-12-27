import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/services/open_food_facts.dart';
import 'package:http/http.dart' as http;

String _productJson() => jsonEncode({
      'status': 1,
      'product': {
        'code': '123',
        'product_name': 'Roti Tawar',
        'nutriments': {
          'energy-kcal_100g': 250,
          'proteins_100g': 9,
          'carbohydrates_100g': 45,
          'fat_100g': 3.5,
          'fiber_100g': 2,
          'sugars_100g': 5,
          'sodium_100g': 0.5, // grams → 500 mg
        },
        'serving_quantity': 40,
      },
    });

void main() {
  OpenFoodFacts _offWith(String body, {int status = 200}) => OpenFoodFacts(
        get: (url) async => http.Response(body, status),
      );

  group('fetchByBarcode', () {
    test('parses product into OffProduct with per-100g nutrition', () async {
      final off = _offWith(_productJson());
      final p = await off.fetchByBarcode('123');

      expect(p, isNotNull);
      expect(p!.name, 'Roti Tawar');
      expect(p.barcode, '123');
      expect(p.per100g.calories, 250);
      expect(p.per100g.proteinG, 9);
      expect(p.per100g.carbsG, 45);
      expect(p.per100g.fatG, 3.5);
      expect(p.servingG, 40);
    });

    test('converts sodium from grams to milligrams', () async {
      final off = _offWith(_productJson());
      final p = await off.fetchByBarcode('123');
      expect(p!.per100g.sodiumMg, 500); // 0.5g * 1000
    });

    test('missing nutriments default to zero (no crash)', () async {
      final body = jsonEncode({
        'status': 1,
        'product': {'code': 'x', 'product_name': 'Polos'},
      });
      final off = _offWith(body);
      final p = await off.fetchByBarcode('x');
      expect(p, isNotNull);
      expect(p!.per100g.calories, 0);
      expect(p.per100g.proteinG, 0);
      expect(p.servingG, isNull);
    });

    test('status 0 (not found) returns null', () async {
      final off = _offWith(jsonEncode({'status': 0}));
      expect(await off.fetchByBarcode('nope'), isNull);
    });

    test('http error returns null', () async {
      final off = _offWith('err', status: 500);
      expect(await off.fetchByBarcode('123'), isNull);
    });

    test('empty product name returns null', () async {
      final body = jsonEncode({
        'status': 1,
        'product': {'code': 'x', 'product_name': ''},
      });
      final off = _offWith(body);
      expect(await off.fetchByBarcode('x'), isNull);
    });
  });

  group('search', () {
    test('parses product list', () async {
      final body = jsonEncode({
        'products': [
          {'code': '1', 'product_name': 'Milk', 'nutriments': {}},
          {'code': '2', 'product_name': 'Cheese'},
          {'code': '', 'product_name': 'Skip'}, // no barcode → skipped
        ],
      });
      final off = _offWith(body);
      final results = await off.search('milk');
      expect(results.length, 2);
      expect(results[0].name, 'Milk');
      expect(results[1].barcode, '2');
    });

    test('error returns empty list', () async {
      final off = _offWith('err', status: 500);
      expect(await off.search('x'), isEmpty);
    });
  });
}
