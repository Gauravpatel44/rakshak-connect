import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/breadcrumb_model.dart';

/// Manages high-performance persistent breadcrumb storage using streaming file append
/// instead of monolithic SharedPreferences list rewrites.
class BreadcrumbStorageService {
  static final BreadcrumbStorageService _instance =
      BreadcrumbStorageService._internal();
  factory BreadcrumbStorageService() => _instance;
  BreadcrumbStorageService._internal();

  static const String _trailFileName = 'breadcrumbs_trail.jsonl';
  static const String _metaFileName = 'breadcrumbs_meta.json';
  static const int _maxRetainedPoints = 1500;

  File? _trailFile;
  File? _metaFile;

  Future<File> _getTrailFile() async {
    if (_trailFile != null) return _trailFile!;
    final dir = await getApplicationDocumentsDirectory();
    _trailFile = File('${dir.path}/$_trailFileName');
    return _trailFile!;
  }

  Future<File> _getMetaFile() async {
    if (_metaFile != null) return _metaFile!;
    final dir = await getApplicationDocumentsDirectory();
    _metaFile = File('${dir.path}/$_metaFileName');
    return _metaFile!;
  }

  /// Appends a single GPS breadcrumb point to the persistent file
  Future<void> appendPoint(BreadcrumbModel point, double totalDistance) async {
    try {
      final file = await _getTrailFile();
      final line = '${point.toJson()}\n';
      await file.writeAsString(line, mode: FileMode.append, flush: false);

      // Persist distance metadata
      final metaFile = await _getMetaFile();
      final meta = jsonEncode({
        'totalDistance': totalDistance,
        'lastUpdated': DateTime.now().toIso8601String(),
      });
      await metaFile.writeAsString(meta, flush: false);
    } catch (e) {
      debugPrint('⚠️ BreadcrumbStorageService: Failed to append point: $e');
    }
  }

  /// Loads the entire saved breadcrumb trail from disk
  Future<List<BreadcrumbModel>> loadSavedTrail() async {
    try {
      final file = await _getTrailFile();
      if (!await file.exists()) return [];

      final lines = await file.readAsLines();
      if (lines.isEmpty) return [];

      final points = <BreadcrumbModel>[];
      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        try {
          points.add(BreadcrumbModel.fromJson(trimmed));
        } catch (_) {}
      }

      // If trail exceeds retention limit, prune on disk
      if (points.length > _maxRetainedPoints) {
        final pruned = points.sublist(points.length - _maxRetainedPoints);
        await saveFullTrail(pruned);
        return pruned;
      }

      return points;
    } catch (e) {
      debugPrint('⚠️ BreadcrumbStorageService: Failed to load trail: $e');
      return [];
    }
  }

  /// Loads the saved total distance
  Future<double> loadSavedTotalDistance() async {
    try {
      final metaFile = await _getMetaFile();
      if (!await metaFile.exists()) return 0.0;

      final content = await metaFile.readAsString();
      final data = jsonDecode(content) as Map<String, dynamic>;
      return (data['totalDistance'] as num?)?.toDouble() ?? 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  /// Rewrites the entire trail file (used for pruning or initialization)
  Future<void> saveFullTrail(List<BreadcrumbModel> trail) async {
    try {
      final file = await _getTrailFile();
      final buffer = StringBuffer();
      for (final point in trail) {
        buffer.writeln(point.toJson());
      }
      await file.writeAsString(buffer.toString(), flush: true);
    } catch (e) {
      debugPrint('⚠️ BreadcrumbStorageService: Failed to save full trail: $e');
    }
  }

  /// Clears the trail and resets metadata
  Future<void> clearTrail() async {
    try {
      final file = await _getTrailFile();
      if (await file.exists()) {
        await file.delete();
      }
      final metaFile = await _getMetaFile();
      if (await metaFile.exists()) {
        await metaFile.delete();
      }
    } catch (e) {
      debugPrint('⚠️ BreadcrumbStorageService: Failed to clear trail: $e');
    }
  }

  /// Calculates total bytes used by the breadcrumb trail and meta files on disk
  Future<int> getTrailStorageBytes() async {
    int total = 0;
    try {
      final file = await _getTrailFile();
      if (await file.exists()) total += await file.length();
      final meta = await _getMetaFile();
      if (await meta.exists()) total += await meta.length();
    } catch (_) {}
    return total;
  }

  /// Prunes breadcrumb points older than [retentionDays]
  Future<int> pruneOldPoints({int retentionDays = 14}) async {
    try {
      final points = await loadSavedTrail();
      if (points.isEmpty) return 0;
      final cutoff = DateTime.now().subtract(Duration(days: retentionDays));
      final valid = points.where((p) => p.timestamp.isAfter(cutoff)).toList();
      final removed = points.length - valid.length;
      if (removed > 0) {
        await saveFullTrail(valid);
        debugPrint('🧹 BreadcrumbStorageService: Pruned $removed old breadcrumb point(s)');
      }
      return removed;
    } catch (e) {
      debugPrint('⚠️ BreadcrumbStorageService: Pruning error: $e');
      return 0;
    }
  }
}
