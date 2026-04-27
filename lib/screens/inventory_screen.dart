import 'dart:async';

import 'package:flutter/material.dart';

import '../data/bale_repository.dart';
import '../models/bale.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';
import 'bale_detail_screen.dart';
import 'bale_form_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final BaleRepository _repository = BaleRepository.instance;
  final TextEditingController _searchController = TextEditingController();

  List<Bale> _bales = const [];
  List<String> _typeOptions = const [];
  List<String> _brandOptions = const [];

  bool _isLoading = true;
  BaleStatus? _statusFilter;
  String? _typeFilter;
  String? _brandFilter;

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    final values = await Future.wait([
      _repository.listBales(
        search: _searchController.text.trim(),
        status: _statusFilter,
        type: _typeFilter,
        brand: _brandFilter,
      ),
      _repository.getDistinctValues('type'),
      _repository.getDistinctValues('brand'),
    ]);

    if (!mounted) {
      return;
    }

    setState(() {
      _bales = values[0] as List<Bale>;
      _typeOptions = values[1] as List<String>;
      _brandOptions = values[2] as List<String>;
      _isLoading = false;
    });
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), _loadData);
  }

  Future<void> _openNewForm() async {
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
      await _loadData();
    }
  }

  Future<void> _openDetail(Bale bale) async {
    final wasDeleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BaleDetailScreen(initialBale: bale),
      ),
    );
    if (!mounted) {
      return;
    }
    if (wasDeleted == true) {
      _showMessage('Fardo eliminado correctamente');
    }
    await _loadData();
  }

  Future<bool> _confirmDelete(Bale bale) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Eliminar fardo'),
          content: Text(
            'Se eliminara el fardo ${bale.barcode}. Esta accion no se puede deshacer.',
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
    return result ?? false;
  }

  Future<void> _deleteBale(Bale bale) async {
    if (bale.id == null) {
      _showMessage('No se pudo eliminar el fardo');
      return;
    }

    try {
      await _repository.deleteBale(bale.id!);
      if (!mounted) {
        return;
      }
      _showMessage('Fardo eliminado correctamente');
      await _loadData();
    } catch (_) {
      if (!mounted) {
        return;
      }
      _showMessage('No se pudo eliminar el fardo');
      await _loadData();
    }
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
        title: const Text('Inventario'),
        actions: [
          IconButton(
            tooltip: 'Nuevo fardo',
            onPressed: _openNewForm,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          _loadData();
                        },
                        icon: const Icon(Icons.close),
                      )
                    : null,
                hintText: 'Buscar por codigo, tipo o marca',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Todos'),
                  selected: _statusFilter == null,
                  onSelected: (_) {
                    _statusFilter = null;
                    _loadData();
                  },
                ),
                ChoiceChip(
                  label: const Text('Disponibles'),
                  selected: _statusFilter == BaleStatus.available,
                  onSelected: (_) {
                    _statusFilter = BaleStatus.available;
                    _loadData();
                  },
                ),
                ChoiceChip(
                  label: const Text('Vendidos'),
                  selected: _statusFilter == BaleStatus.sold,
                  onSelected: (_) {
                    _statusFilter = BaleStatus.sold;
                    _loadData();
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    value: _typeFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Tipo',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Todos'),
                      ),
                      ..._typeOptions.map(
                        (type) => DropdownMenuItem<String?>(
                          value: type,
                          child: Text(type),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      _typeFilter = value;
                      _loadData();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    value: _brandFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Marca',
                      prefixIcon: Icon(Icons.sell_outlined),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Todas'),
                      ),
                      ..._brandOptions.map(
                        (brand) => DropdownMenuItem<String?>(
                          value: brand,
                          child: Text(brand),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      _brandFilter = value;
                      _loadData();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_bales.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(Icons.inventory_2_outlined, size: 44),
                      const SizedBox(height: 10),
                      Text(
                        'No hay resultados para los filtros actuales.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              )
            else
              ..._bales.map(
                (bale) => Dismissible(
                  key: ValueKey('bale_${bale.id ?? bale.barcode}'),
                  direction: DismissDirection.endToStart,
                  confirmDismiss: (_) => _confirmDelete(bale),
                  onDismissed: (_) {
                    setState(() {
                      _bales = _bales.where((item) => item.id != bale.id).toList();
                    });
                    unawaited(_deleteBale(bale));
                  },
                  background: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Icon(
                      Icons.delete_outline,
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                  child: Card(
                    child: ListTile(
                      onTap: () => _openDetail(bale),
                      title: Text(
                        bale.barcode,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${bale.type} - ${bale.brand}'),
                            const SizedBox(height: 2),
                            Text('Ingreso: ${formatDateTime(bale.entryDate)}'),
                            if (bale.location != null && bale.location!.trim().isNotEmpty)
                              Text('Ubicacion: ${bale.location}'),
                          ],
                        ),
                      ),
                      leading: StatusBadge(status: bale.status),
                      trailing: SizedBox(
                        width: 120,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              bale.isSold
                                  ? formatMoney(bale.soldPrice ?? 0)
                                  : formatMoney(bale.expectedSalePrice),
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              bale.isSold
                                  ? 'Gan: ${formatMoney(bale.realizedProfit)}'
                                  : 'Est: ${formatMoney(bale.estimatedProfit)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewForm,
        label: const Text('Nuevo'),
        icon: const Icon(Icons.add),
      ),
    );
  }
}
