import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../models/meal.dart';
import '../../providers/repository_providers.dart';
import '../../services/open_food_facts.dart';

/// Barcode scanner → Open Food Facts → nutrition preview → save.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final _controller = MobileScannerController();
  bool _handling = false;
  bool _found = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling || _found) return;
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null || code.isEmpty) return;

    setState(() => _handling = true);
    await _controller.stop();

    try {
      final product =
          await ref.read(openFoodFactsProvider).fetchByBarcode(code);
      if (product == null) {
        _showMessage('Barcode tidak ditemukan di Open Food Facts.');
        await _controller.start();
        setState(() => _handling = false);
        return;
      }
      if (mounted) {
        setState(() => _found = true);
        await _showPreview(product);
      }
    } catch (_) {
      _showMessage('Gagal memuat data produk.');
      await _controller.start();
      setState(() => _handling = false);
    }
  }

  Future<void> _showPreview(OffProduct product) async {
    final per100 = product.per100g;
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(product.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${per100.calories.round()} kkal / 100 g'),
            Text('Protein ${per100.proteinG.round()} g'),
            Text('Karbo ${per100.carbsG.round()} g'),
            Text('Lemak ${per100.fatG.round()} g'),
            const SizedBox(height: 8),
            Text(
              'Barcode: ${product.barcode}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (save == true) {
      final meal = Meal(
        id: '',
        name: product.name,
        mealType: _mealTypeNow(),
        portion: 1,
        perPortion: per100,
        loggedAt: DateTime.now(),
        source: 'manual',
      );
      try {
        await ref.read(mealRepositoryProvider).insert(meal);
        _showMessage('Tersimpan ✓');
      } catch (_) {
        _showMessage('Gagal menyimpan.');
      }
    }

    if (mounted) Navigator.of(context).pop();
  }

  String _mealTypeNow() {
    final h = DateTime.now().hour;
    if (h >= 4 && h < 10) return 'breakfast';
    if (h >= 10 && h < 15) return 'lunch';
    if (h >= 15 && h < 20) return 'dinner';
    return 'snack';
  }

  void _showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Barcode')),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),
          if (_handling)
            const ColoredBox(
              color: Color(0x88000000),
              child: Center(child: CircularProgressIndicator()),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 24,
            child: Center(
              child: Text(
                'Arahkan kamera ke barcode makanan',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.white,
                      shadows: const [
                        Shadow(blurRadius: 8, color: Colors.black),
                      ],
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
