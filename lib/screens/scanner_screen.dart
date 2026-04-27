import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/bale_repository.dart';
import '../models/bale.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';
import 'bale_detail_screen.dart';
import 'bale_form_screen.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> with WidgetsBindingObserver {
  final BaleRepository _repository = BaleRepository.instance;
  final MobileScannerController _controller = MobileScannerController();

  bool _isProcessing = false;
  String? _lastCode;
  DateTime? _lastScanDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_resumeScanner());
    } else if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      unawaited(_pauseScanner());
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) {
      return;
    }

    final barcode = capture.barcodes
        .map((item) => item.rawValue)
        .whereType<String>()
        .map((item) => item.trim())
        .firstWhere((item) => item.isNotEmpty, orElse: () => '');

    if (barcode.isEmpty) {
      return;
    }

    final now = DateTime.now();
    if (_lastCode == barcode &&
        _lastScanDate != null &&
        now.difference(_lastScanDate!).inMilliseconds < 1800) {
      return;
    }

    _lastCode = barcode;
    _lastScanDate = now;
    unawaited(_handleBarcode(barcode));
  }

  Future<void> _handleBarcode(String barcode) async {
    // Pausamos cÃ¡mara para evitar mÃºltiples detecciones mientras resolvemos el flujo.
    setState(() => _isProcessing = true);
    await _pauseScanner();

    final bale = await _repository.getByBarcode(barcode);
    if (!mounted) {
      return;
    }

    if (bale == null) {
      _showMessage('CÃ³digo no registrado, completa el formulario');
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => BaleFormScreen(initialBarcode: barcode),
        ),
      );
      if (!mounted) {
        return;
      }
      if (saved == true) {
        _showMessage('Fardo guardado correctamente');
      }
    } else {
      await _showExistingBaleActions(bale);
    }

    if (!mounted) {
      return;
    }
    await _resumeScanner();
    setState(() => _isProcessing = false);
  }

  Future<void> _showExistingBaleActions(Bale bale) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.verified_rounded, color: Colors.green),
                  const SizedBox(width: 8),
                  Text(
                    'Fardo ya registrado',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                bale.barcode,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
              ),
              const SizedBox(height: 4),
              Text('${bale.type} - ${bale.brand}'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusBadge(status: bale.status),
                  Chip(label: Text('Compra: ${formatMoney(bale.purchasePrice)}')),
                  Chip(
                    label: Text(
                      bale.isSold
                          ? 'Venta: ${formatMoney(bale.soldPrice ?? 0)}'
                          : 'Venta: ${formatMoney(bale.expectedSalePrice)}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).pop('detail'),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Ver informaciÃ³n completa'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(context).pop('similar'),
                  icon: const Icon(Icons.copy_all_rounded),
                  label: const Text('Nuevo similar'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop('continue'),
                  child: const Text('Seguir escaneando'),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (!mounted) {
      return;
    }

    if (action == 'detail') {
      final wasDeleted = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => BaleDetailScreen(initialBale: bale),
        ),
      );
      if (wasDeleted == true && mounted) {
        _showMessage('Fardo eliminado correctamente');
      }
      return;
    }

    if (action == 'similar') {
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => BaleFormScreen(templateBale: bale),
        ),
      );
      if (saved == true && mounted) {
        _showMessage('Fardo guardado correctamente');
      }
    }
  }

  Future<void> _pauseScanner() async {
    try {
      await _controller.stop();
    } catch (_) {}
  }

  Future<void> _resumeScanner() async {
    try {
      await _controller.start();
    } catch (_) {}
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Escanear fardo'),
        actions: [
          IconButton(
            tooltip: 'Registro manual',
            onPressed: () async {
              final saved = await Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (_) => const BaleFormScreen(),
                ),
              );
              if (!mounted) {
                return;
              }
              if (saved == true) {
                _showMessage('Fardo guardado correctamente');
              }
            },
            icon: const Icon(Icons.add_box_outlined),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 22,
            child: Card(
              color: Colors.black.withOpacity(0.75),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.camera_alt_outlined, color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _isProcessing
                            ? 'Procesando cÃ³digo...'
                            : 'Apunta al cÃ³digo de barras para buscar o registrar.',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ),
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

