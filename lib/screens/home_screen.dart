import 'dart:async';

import 'package:flutter/material.dart';

import '../data/bale_repository.dart';
import '../data/data_sync_service.dart';
import '../models/bale.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';
import 'bale_form_screen.dart';
import 'inventory_screen.dart';
import 'scanner_screen.dart';

enum _HomeAction {
  shareData,
  importData,
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final BaleRepository _repository = BaleRepository.instance;
  final DataSyncService _syncService = DataSyncService();

  HomeStats _stats = HomeStats.empty();
  List<Bale> _recentBales = const [];
  bool _loading = true;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDashboard());
  }

  Future<void> _loadDashboard() async {
    setState(() => _loading = true);
    final values = await Future.wait([
      _repository.getHomeStats(),
      _repository.getRecentBales(),
    ]);

    if (!mounted) {
      return;
    }
    setState(() {
      _stats = values[0] as HomeStats;
      _recentBales = values[1] as List<Bale>;
      _loading = false;
    });
  }

  Future<void> _openScanner() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ScannerScreen()),
    );
    if (!mounted) {
      return;
    }
    await _loadDashboard();
  }

  Future<void> _openInventory() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const InventoryScreen()),
    );
    if (!mounted) {
      return;
    }
    await _loadDashboard();
  }

  Future<void> _openNewForm({Bale? template}) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BaleFormScreen(templateBale: template),
      ),
    );
    if (!mounted) {
      return;
    }
    if (result == true) {
      _showMessage('Fardillo guardado correctamente');
      await _loadDashboard();
    }
  }

  Future<void> _onMenuAction(_HomeAction action) async {
    switch (action) {
      case _HomeAction.shareData:
        await _shareData();
        return;
      case _HomeAction.importData:
        await _importData();
        return;
    }
  }

  Future<void> _shareData() async {
    if (_isSyncing) {
      return;
    }
    setState(() => _isSyncing = true);
    try {
      final total = await _syncService.shareBackupFile();
      if (!mounted) {
        return;
      }
      _showMessage('Backup listo. Registros en archivo: $total');
    } catch (_) {
      if (!mounted) {
        return;
      }
      _showMessage('No se pudo compartir el backup');
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  Future<void> _importData() async {
    if (_isSyncing) {
      return;
    }

    final replaceExisting = await _askImportMode();
    if (replaceExisting == null) {
      return;
    }

    setState(() => _isSyncing = true);
    try {
      final imported = await _syncService.importBackupFile(
        replaceExisting: replaceExisting,
      );
      if (!mounted) {
        return;
      }
      if (imported == 0) {
        _showMessage('Importacion cancelada o sin datos validos');
      } else {
        _showMessage('Importacion completada. Registros: $imported');
        await _loadDashboard();
      }
    } on FormatException catch (error) {
      if (!mounted) {
        return;
      }
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }
      _showMessage('No se pudo importar el backup');
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  Future<bool?> _askImportMode() {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Importar datos'),
          content: const Text(
            'Elige como cargar el backup recibido.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Combinar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Reemplazar todo'),
            ),
          ],
        );
      },
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fardillos'),
        actions: [
          if (_isSyncing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            PopupMenuButton<_HomeAction>(
              onSelected: _onMenuAction,
              itemBuilder: (context) => const [
                PopupMenuItem<_HomeAction>(
                  value: _HomeAction.shareData,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.wifi_tethering_rounded),
                    title: Text('Compartir backup'),
                  ),
                ),
                PopupMenuItem<_HomeAction>(
                  value: _HomeAction.importData,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.file_download_outlined),
                    title: Text('Importar backup'),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboard,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Operacion rapida',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Registra y consulta fardillos en segundos.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _openScanner,
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 30),
                      label: const Text('Escanear codigo de barras'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openNewForm(),
                            icon: const Icon(Icons.add_box_outlined),
                            label: const Text('Registro rapido'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _openInventory,
                            icon: const Icon(Icons.inventory_2_outlined),
                            label: const Text('Inventario'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              _StatsGrid(stats: _stats),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ultimos fardillos',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 10),
                      if (_recentBales.isEmpty)
                        Text(
                          'Aun no hay fardillos cargados.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        )
                      else
                        ..._recentBales.map(
                          (bale) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              bale.barcode,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text('${bale.type} - ${bale.brand}'),
                            leading: StatusBadge(status: bale.status),
                            trailing: TextButton.icon(
                              onPressed: () => _openNewForm(template: bale),
                              icon: const Icon(Icons.copy_all_rounded),
                              label: const Text('Nuevo similar'),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});

  final HomeStats stats;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatsCard(
                title: 'Disponibles',
                value: '${stats.availableCount}',
                icon: Icons.check_circle_outline,
                color: const Color(0xFF0E7A3E),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatsCard(
                title: 'Vendidos',
                value: '${stats.soldCount}',
                icon: Icons.sell_outlined,
                color: const Color(0xFFB42318),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatsCard(
                title: 'Inversion',
                value: formatMoney(stats.totalInvestment),
                icon: Icons.savings_outlined,
                color: const Color(0xFF024D73),
                valueStyle: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatsCard(
                title: 'Ganancia',
                value: formatMoney(stats.realizedProfit),
                icon: Icons.trending_up_rounded,
                color: const Color(0xFF7A3E0E),
                valueStyle: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.valueStyle,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 10),
            Text(
              value,
              style: valueStyle ??
                  Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
