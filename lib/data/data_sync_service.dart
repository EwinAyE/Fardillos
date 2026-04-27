import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'bale_repository.dart';

class DataSyncService {
  DataSyncService({BaleRepository? repository})
      : _repository = repository ?? BaleRepository.instance;

  final BaleRepository _repository;

  Future<int> shareBackupFile() async {
    final rows = await _repository.exportRowsForTransfer();
    final now = DateTime.now();
    final payload = <String, Object?>{
      'app': 'Fardillos',
      'schema_version': 1,
      'exported_at': now.toIso8601String(),
      'rows': rows,
    };

    final tempDir = await getTemporaryDirectory();
    final fileName = 'fardillos_backup_${_compactDate(now)}.json';
    final filePath = path.join(tempDir.path, fileName);
    final file = File(filePath);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
      flush: true,
    );

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath)],
        subject: 'Backup Fardillos',
        text: 'Backup exportado desde Fardillos',
      ),
    );

    return rows.length;
  }

  Future<int> importBackupFile({bool replaceExisting = false}) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      dialogTitle: 'Selecciona un backup de Fardillos',
    );

    if (result == null || result.files.isEmpty) {
      return 0;
    }

    final selected = result.files.single;
    if (selected.path == null || selected.path!.trim().isEmpty) {
      throw const FormatException('No se pudo abrir el archivo seleccionado.');
    }

    final rawText = await File(selected.path!).readAsString();
    final decoded = jsonDecode(rawText);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('El backup no tiene un formato valido.');
    }

    final dynamic rowsData = decoded['rows'];
    if (rowsData is! List) {
      throw const FormatException('El archivo no contiene registros para importar.');
    }

    final rows = rowsData
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);

    return _repository.importRowsFromTransfer(
      rows,
      replaceExisting: replaceExisting,
    );
  }

  String _compactDate(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final m = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    final h = value.hour.toString().padLeft(2, '0');
    final min = value.minute.toString().padLeft(2, '0');
    final s = value.second.toString().padLeft(2, '0');
    return '$y$m${d}_$h$min$s';
  }
}
