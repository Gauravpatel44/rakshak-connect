import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sos_app/services/audio_recorder_service.dart';

void main() {
  group('AudioRecorderService Retention & Purge Tests', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('audio_retention_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('cleanOldRecordings purges recordings older than retention threshold', () async {
      final now = DateTime.now();

      // 1. Create an old audio file (10 days old)
      final oldEpoch = now.subtract(const Duration(days: 10)).millisecondsSinceEpoch;
      final oldFile = File('${tempDir.path}/emergency_audio_$oldEpoch.m4a');
      await oldFile.writeAsString('dummy old audio data');

      // 2. Create a recent audio file (1 day old)
      final recentEpoch = now.subtract(const Duration(days: 1)).millisecondsSinceEpoch;
      final recentFile = File('${tempDir.path}/emergency_audio_$recentEpoch.m4a');
      await recentFile.writeAsString('dummy recent audio data');

      // 3. Create an unrelated file
      final unrelatedFile = File('${tempDir.path}/other_file.txt');
      await unrelatedFile.writeAsString('do not delete');

      // Execute retention cleanup with 7-day retention window
      final purgedCount = await AudioRecorderService.cleanOldRecordings(
        retentionDays: 7,
        targetDir: tempDir,
      );

      expect(purgedCount, 1);
      expect(oldFile.existsSync(), isFalse);
      expect(recentFile.existsSync(), isTrue);
      expect(unrelatedFile.existsSync(), isTrue);
    });

    test('clearAllRecordings deletes all audio recordings immediately', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final file1 = File('${tempDir.path}/emergency_audio_${now - 1000}.m4a');
      final file2 = File('${tempDir.path}/emergency_audio_${now - 2000}.m4a');
      final unrelated = File('${tempDir.path}/contacts.json');

      await file1.writeAsString('audio 1');
      await file2.writeAsString('audio 2');
      await unrelated.writeAsString('keep this');

      final wipedCount = await AudioRecorderService.clearAllRecordings(targetDir: tempDir);

      expect(wipedCount, 2);
      expect(file1.existsSync(), isFalse);
      expect(file2.existsSync(), isFalse);
      expect(unrelated.existsSync(), isTrue);
    });

    test('getAudioStorageBytes calculates sum of recording file lengths', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final file1 = File('${tempDir.path}/emergency_audio_${now - 1000}.m4a');
      final file2 = File('${tempDir.path}/emergency_audio_${now - 2000}.m4a');

      await file1.writeAsBytes([1, 2, 3, 4, 5]); // 5 bytes
      await file2.writeAsBytes([10, 20, 30]); // 3 bytes

      final totalBytes = await AudioRecorderService.getAudioStorageBytes(targetDir: tempDir);
      expect(totalBytes, 8);
    });
  });
}
