import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Service to handle automatic background ambient audio recording during emergency SOS
class AudioRecorderService {
  final AudioRecorder _recorder = AudioRecorder();
  Timer? _stopTimer;
  String? _currentRecordingPath;
  bool _isRecording = false;

  bool get isRecording => _isRecording;

  /// Start recording ambient emergency audio for [durationSeconds] (default 20 seconds)
  Future<String?> startEmergencyRecording({int durationSeconds = 20}) async {
    try {
      if (await _recorder.hasPermission()) {
        final dir = await getApplicationDocumentsDirectory();
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final path = '${dir.path}/emergency_audio_$timestamp.m4a';

        _currentRecordingPath = path;
        _isRecording = true;

        await _recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 64000,
            sampleRate: 44100,
          ),
          path: path,
        );

        debugPrint('🎙️ AudioRecorderService: Emergency recording started at $path');

        // Automatically stop after durationSeconds
        _stopTimer?.cancel();
        _stopTimer = Timer(Duration(seconds: durationSeconds), () async {
          await stopRecording();
        });

        return path;
      } else {
        debugPrint('⚠️ AudioRecorderService: Microphone permission denied.');
        return null;
      }
    } catch (e) {
      debugPrint('⚠️ AudioRecorderService: Recording failed to start: $e');
      _isRecording = false;
      return null;
    }
  }

  /// Stop current recording and return the saved audio path
  Future<String?> stopRecording() async {
    _stopTimer?.cancel();
    _stopTimer = null;

    if (!_isRecording) return _currentRecordingPath;

    try {
      final path = await _recorder.stop();
      _isRecording = false;
      debugPrint('🎙️ AudioRecorderService: Recording stopped successfully. File: $path');
      return path ?? _currentRecordingPath;
    } catch (e) {
      debugPrint('⚠️ AudioRecorderService: Failed to stop recording: $e');
      _isRecording = false;
      return _currentRecordingPath;
    }
  }

  /// Check if an audio file exists locally (resolving both absolute and relative document paths)
  static bool audioFileExists(String? path) {
    if (path == null || path.isEmpty) return false;
    if (path.startsWith('http')) return true;
    return File(path).existsSync();
  }

  /// Resolve file path to ensure persistence across Android app directory reallocations
  static Future<String?> resolveAudioPath(String? path) async {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http')) return path;

    final directFile = File(path);
    if (directFile.existsSync()) return path;

    try {
      final dir = await getApplicationDocumentsDirectory();
      final filename = path.split(RegExp(r'[/\\]')).last;
      final resolved = '${dir.path}/$filename';
      if (File(resolved).existsSync()) return resolved;
    } catch (_) {}

    return path;
  }

  /// Delete a specific recording file if it exists locally
  static Future<bool> deleteAudioFile(String? path) async {
    if (path == null || path.isEmpty) return false;
    try {
      final resolved = await resolveAudioPath(path);
      if (resolved != null) {
        final f = File(resolved);
        if (await f.exists()) {
          await f.delete();
          debugPrint('🗑️ AudioRecorderService: Deleted audio file at $resolved');
          return true;
        }
      }
    } catch (e) {
      debugPrint('⚠️ AudioRecorderService: Failed to delete audio file: $e');
    }
    return false;
  }

  /// Cleans up emergency recordings older than [retentionDays] (default 7 days).
  /// Allows injecting [targetDir] for unit testing.
  static Future<int> cleanOldRecordings({
    int retentionDays = 7,
    Directory? targetDir,
  }) async {
    int deletedCount = 0;
    try {
      final dir = targetDir ?? await getApplicationDocumentsDirectory();
      if (!await dir.exists()) return 0;

      final now = DateTime.now();
      final cutoff = now.subtract(Duration(days: retentionDays));
      final files = dir.listSync();

      for (final entity in files) {
        if (entity is File &&
            entity.path.contains('emergency_audio_') &&
            entity.path.endsWith('.m4a')) {
          DateTime? fileDate;

          // Try parsing timestamp from filename e.g. emergency_audio_1726488000000.m4a
          final match = RegExp(r'emergency_audio_(\d+)').firstMatch(entity.path);
          if (match != null) {
            final epoch = int.tryParse(match.group(1)!);
            if (epoch != null) {
              fileDate = DateTime.fromMillisecondsSinceEpoch(epoch);
            }
          }

          // Fallback to file system last modified date
          fileDate ??= entity.lastModifiedSync();

          if (fileDate.isBefore(cutoff)) {
            await entity.delete();
            deletedCount++;
            debugPrint('🧹 AudioRecorderService: Auto-purged old recording ${entity.path}');
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ AudioRecorderService: Retention cleanup failed: $e');
    }
    return deletedCount;
  }

  /// Wipes all local emergency audio recordings immediately.
  /// Allows injecting [targetDir] for unit testing.
  static Future<int> clearAllRecordings({Directory? targetDir}) async {
    int deletedCount = 0;
    try {
      final dir = targetDir ?? await getApplicationDocumentsDirectory();
      if (!await dir.exists()) return 0;

      final files = dir.listSync();
      for (final entity in files) {
        if (entity is File &&
            entity.path.contains('emergency_audio_') &&
            entity.path.endsWith('.m4a')) {
          await entity.delete();
          deletedCount++;
        }
      }
      debugPrint('🧹 AudioRecorderService: Wiped $deletedCount emergency recording(s)');
    } catch (e) {
      debugPrint('⚠️ AudioRecorderService: Clear all recordings failed: $e');
    }
    return deletedCount;
  }

  /// Calculates total bytes used by ambient emergency recordings
  static Future<int> getAudioStorageBytes({Directory? targetDir}) async {
    int totalBytes = 0;
    try {
      final dir = targetDir ?? await getApplicationDocumentsDirectory();
      if (!await dir.exists()) return 0;

      final files = dir.listSync();
      for (final entity in files) {
        if (entity is File &&
            entity.path.contains('emergency_audio_') &&
            entity.path.endsWith('.m4a')) {
          totalBytes += await entity.length();
        }
      }
    } catch (_) {}
    return totalBytes;
  }

  void dispose() {
    _stopTimer?.cancel();
    _recorder.dispose();
  }
}
