import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../data/bale_repository.dart';
import '../models/bale.dart';
import '../utils/formatters.dart';
import 'barcode_capture_screen.dart';

class BaleFormScreen extends StatefulWidget {
  const BaleFormScreen({
    super.key,
    this.initialBarcode,
    this.templateBale,
  });

  final String? initialBarcode;
  final Bale? templateBale;

  @override
  State<BaleFormScreen> createState() => _BaleFormScreenState();
}

class _BaleFormScreenState extends State<BaleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final BaleRepository _repository = BaleRepository.instance;

  final TextEditingController _barcodeController = TextEditingController();
  final TextEditingController _typeController = TextEditingController();
  final TextEditingController _brandController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _purchaseController = TextEditingController();
  final TextEditingController _expectedSaleController = TextEditingController();
  final TextEditingController _soldPriceController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();

  BaleStatus _status = BaleStatus.available;
  DateTime _entryDate = DateTime.now();
  bool _isSaving = false;

  List<String> _typeSuggestions = const [];
  List<String> _brandSuggestions = const [];

  @override
  void initState() {
    super.initState();
    _prefillFromTemplate();
    _loadSuggestions();
  }

  void _prefillFromTemplate() {
    final template = widget.templateBale;
    if (template != null) {
      _typeController.text = template.type;
      _brandController.text = template.brand;
      _weightController.text = template.weightKg.toStringAsFixed(2);
      _purchaseController.text = template.purchasePrice.toStringAsFixed(2);
      _expectedSaleController.text = template.expectedSalePrice.toStringAsFixed(2);
      _locationController.text = template.location ?? '';
    }

    if (widget.initialBarcode != null && widget.initialBarcode!.trim().isNotEmpty) {
      _barcodeController.text = widget.initialBarcode!.trim();
    }

    _entryDate = DateTime.now();
  }

  Future<void> _loadSuggestions() async {
    final values = await Future.wait([
      _repository.getFrequentValues('type'),
      _repository.getFrequentValues('brand'),
    ]);

    if (!mounted) {
      return;
    }

    setState(() {
      _typeSuggestions = values[0] as List<String>;
      _brandSuggestions = values[1] as List<String>;
    });
  }

  Future<void> _scanBarcode() async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => const BarcodeCaptureScreen(),
      ),
    );

    if (!mounted || scanned == null || scanned.trim().isEmpty) {
      return;
    }

    _barcodeController.text = scanned.trim();
    _showMessage('Codigo escaneado correctamente');
  }

  @override
  void dispose() {
    _barcodeController.dispose();
    _typeController.dispose();
    _brandController.dispose();
    _weightController.dispose();
    _purchaseController.dispose();
    _expectedSaleController.dispose();
    _soldPriceController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) {
      return;
    }

    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    final barcode = _barcodeController.text.trim();
    final type = _typeController.text.trim();
    final brand = _brandController.text.trim();
    final location = _locationController.text.trim();
    final weight = _toDouble(_weightController.text)!;
    final purchase = _toDouble(_purchaseController.text)!;
    final expectedSale = _toDouble(_expectedSaleController.text)!;
    final soldPrice = _status == BaleStatus.sold ? _toDouble(_soldPriceController.text) : null;

    setState(() => _isSaving = true);

    try {
      if (await _repository.barcodeExists(barcode)) {
        _showMessage('Fardillo ya registrado');
        setState(() => _isSaving = false);
        return;
      }

      final bale = Bale(
        barcode: barcode,
        type: type,
        brand: brand,
        weightKg: weight,
        entryDate: _entryDate,
        purchasePrice: purchase,
        expectedSalePrice: expectedSale,
        status: _status,
        location: location.isEmpty ? null : location,
        soldPrice: soldPrice,
        soldAt: _status == BaleStatus.sold ? DateTime.now() : null,
      );

      await _repository.createBale(bale);

      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on DatabaseException catch (error) {
      if (!mounted) {
        return;
      }
      final message = error.toString().contains('UNIQUE')
          ? 'Fardillo ya registrado'
          : 'No se pudo guardar el fardillo. Intenta nuevamente.';
      _showMessage(message);
      setState(() => _isSaving = false);
    } catch (_) {
      if (!mounted) {
        return;
      }
      _showMessage('Error inesperado al guardar el fardillo');
      setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  double? _toDouble(String value) {
    final normalized = value.replaceAll(',', '.').trim();
    return double.tryParse(normalized);
  }

  @override
  Widget build(BuildContext context) {
    final isSimilar = widget.templateBale != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isSimilar ? 'Nuevo similar' : 'Registro de fardillo'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (isSimilar || widget.initialBarcode != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    isSimilar
                        ? 'Se copiaron datos del fardillo anterior. Solo cambia el codigo y guarda.'
                        : 'Codigo detectado: completa datos y guarda.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ),
            if (isSimilar || widget.initialBarcode != null) const SizedBox(height: 12),
            _buildTextField(
              controller: _barcodeController,
              label: 'Codigo de barras',
              hint: 'Ej: 7791234567890',
              icon: Icons.qr_code_2_rounded,
              autofocus: widget.initialBarcode == null,
              suffixIcon: IconButton(
                tooltip: 'Escanear codigo',
                onPressed: _scanBarcode,
                icon: const Icon(Icons.photo_camera_outlined),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa un codigo de barras';
                }
                if (value.trim().length < 4) {
                  return 'Codigo demasiado corto';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _typeController,
              label: 'Tipo de fardillo',
              hint: 'Ej: Ropa mixta',
              icon: Icons.category_outlined,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa el tipo';
                }
                return null;
              },
            ),
            _SuggestionChips(
              values: _typeSuggestions,
              onTap: (value) => _typeController.text = value,
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _brandController,
              label: 'Marca',
              hint: 'Ej: Premium Textile',
              icon: Icons.sell_outlined,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa la marca';
                }
                return null;
              },
            ),
            _SuggestionChips(
              values: _brandSuggestions,
              onTap: (value) => _brandController.text = value,
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _weightController,
              label: 'Peso (kg)',
              hint: 'Ej: 47.50',
              icon: Icons.scale_outlined,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (value) {
                final parsed = _toDouble(value ?? '');
                if (parsed == null || parsed <= 0) {
                  return 'Ingresa un peso valido';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _purchaseController,
              label: 'Precio de compra',
              hint: 'Ej: 1200',
              icon: Icons.attach_money_rounded,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (value) {
                final parsed = _toDouble(value ?? '');
                if (parsed == null || parsed < 0) {
                  return 'Ingresa un monto valido';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _expectedSaleController,
              label: 'Precio de venta sugerido',
              hint: 'Ej: 1650',
              icon: Icons.price_change_outlined,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (value) {
                final parsed = _toDouble(value ?? '');
                if (parsed == null || parsed < 0) {
                  return 'Ingresa un monto valido';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<BaleStatus>(
              value: _status,
              decoration: const InputDecoration(
                labelText: 'Estado',
                prefixIcon: Icon(Icons.info_outline),
              ),
              items: BaleStatus.values
                  .map(
                    (status) => DropdownMenuItem<BaleStatus>(
                      value: status,
                      child: Text(status.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() => _status = value);
              },
            ),
            if (_status == BaleStatus.sold) ...[
              const SizedBox(height: 12),
              _buildTextField(
                controller: _soldPriceController,
                label: 'Precio de venta final',
                hint: 'Ej: 1700',
                icon: Icons.paid_outlined,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  final parsed = _toDouble(value ?? '');
                  if (parsed == null || parsed < 0) {
                    return 'Ingresa un precio de venta valido';
                  }
                  return null;
                },
              ),
            ],
            const SizedBox(height: 12),
            _buildTextField(
              controller: _locationController,
              label: 'Ubicacion (opcional)',
              hint: 'Ej: Pasillo B - Estante 3',
              icon: Icons.location_on_outlined,
            ),
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                title: const Text('Fecha de ingreso'),
                subtitle: Text(formatDateTime(_entryDate)),
                leading: const Icon(Icons.event_available_outlined),
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_isSaving ? 'Guardando...' : 'Guardar fardillo'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    bool autofocus = false,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: keyboardType,
      validator: validator,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        suffixIcon: suffixIcon,
      ),
    );
  }
}

class _SuggestionChips extends StatelessWidget {
  const _SuggestionChips({
    required this.values,
    required this.onTap,
  });

  final List<String> values;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: values
            .map(
              (value) => ActionChip(
                label: Text(value),
                onPressed: () => onTap(value),
              ),
            )
            .toList(),
      ),
    );
  }
}
