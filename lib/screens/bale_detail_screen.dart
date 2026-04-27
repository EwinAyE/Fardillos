import 'package:flutter/material.dart';

import '../data/bale_repository.dart';
import '../models/bale.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';
import 'bale_form_screen.dart';

class BaleDetailScreen extends StatefulWidget {
  const BaleDetailScreen({
    super.key,
    required this.initialBale,
  });

  final Bale initialBale;

  @override
  State<BaleDetailScreen> createState() => _BaleDetailScreenState();
}

class _BaleDetailScreenState extends State<BaleDetailScreen> {
  final BaleRepository _repository = BaleRepository.instance;

  late Bale _bale;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _bale = widget.initialBale;
  }

  Future<void> _reload() async {
    final updated = await _repository.getByBarcode(_bale.barcode);
    if (!mounted || updated == null) {
      return;
    }
    setState(() => _bale = updated);
  }

  Future<void> _markAsSold() async {
    if (_bale.id == null || _isUpdating || _bale.isSold) {
      return;
    }

    final price = await _askSoldPrice();
    if (price == null) {
      return;
    }

    setState(() => _isUpdating = true);
    try {
      await _repository.markAsSold(
        id: _bale.id!,
        soldPrice: price,
        soldAt: DateTime.now(),
      );

      if (!mounted) {
        return;
      }

      await _reload();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fardo marcado como vendido')),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo registrar la venta')),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  Future<double?> _askSoldPrice() async {
    final formKey = GlobalKey<FormState>();
    final controller = TextEditingController(
      text: _bale.expectedSalePrice.toStringAsFixed(2),
    );

    return showDialog<double>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Registrar venta'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Precio de venta',
                prefixIcon: Icon(Icons.attach_money_rounded),
              ),
              validator: (value) {
                final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
                if (parsed == null || parsed < 0) {
                  return 'Ingresa un precio válido';
                }
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final form = formKey.currentState;
                if (form == null || !form.validate()) {
                  return;
                }
                final parsed = double.parse(controller.text.replaceAll(',', '.'));
                Navigator.of(context).pop(parsed);
              },
              child: const Text('Guardar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _createSimilar() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BaleFormScreen(templateBale: _bale),
      ),
    );
    if (!mounted) {
      return;
    }
    if (result == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fardo guardado correctamente')),
      );
    }
  }

  Future<void> _deleteBale() async {
    if (_bale.id == null || _isUpdating) {
      return;
    }

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Eliminar fardo'),
          content: Text(
            'Se eliminara el fardo ${_bale.barcode}. Esta accion no se puede deshacer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true || !mounted) {
      return;
    }

    setState(() => _isUpdating = true);
    try {
      await _repository.deleteBale(_bale.id!);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo eliminar el fardo')),
      );
      setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final errorColor = Theme.of(context).colorScheme.error;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle del fardo'),
        actions: [
          IconButton(
            tooltip: 'Eliminar fardo',
            onPressed: _isUpdating ? null : _deleteBale,
            icon: Icon(Icons.delete_outline, color: errorColor),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _bale.barcode,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      StatusBadge(status: _bale.status),
                      const SizedBox(width: 8),
                      Chip(label: Text('${_bale.weightKg.toStringAsFixed(2)} kg')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${_bale.type} - ${_bale.brand}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text('Ingreso: ${formatDateTime(_bale.entryDate)}'),
                  if (_bale.location != null && _bale.location!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Ubicación: ${_bale.location}'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Finanzas',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 10),
                  _FinanceRow(label: 'Precio de compra', value: formatMoney(_bale.purchasePrice)),
                  _FinanceRow(label: 'Precio sugerido', value: formatMoney(_bale.expectedSalePrice)),
                  _FinanceRow(
                    label: 'Precio de venta',
                    value: _bale.isSold ? formatMoney(_bale.soldPrice ?? 0) : 'Pendiente',
                  ),
                  _FinanceRow(
                    label: 'Ganancia',
                    value: _bale.isSold
                        ? formatMoney(_bale.realizedProfit)
                        : formatMoney(_bale.estimatedProfit),
                    highlight: true,
                  ),
                  if (_bale.soldAt != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Venta registrada: ${formatDateTime(_bale.soldAt!)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (!_bale.isSold)
            ElevatedButton.icon(
              onPressed: _isUpdating ? null : _markAsSold,
              icon: _isUpdating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sell_rounded),
              label: Text(_isUpdating ? 'Guardando...' : 'Marcar como vendido'),
            ),
          if (!_bale.isSold) const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: _createSimilar,
            icon: const Icon(Icons.copy_all_rounded),
            label: const Text('Nuevo similar'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _isUpdating ? null : _deleteBale,
            icon: Icon(Icons.delete_outline, color: errorColor),
            label: Text(
              'Eliminar fardo',
              style: TextStyle(color: errorColor, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _FinanceRow extends StatelessWidget {
  const _FinanceRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium,
            ),
          ),
          Text(
            value,
            style: highlight
                ? textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
