import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/local/models/local_comic_entity.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/features/archive/data/repositories/local_archive_repository.dart';
import 'package:mekuru/features/archive/data/sources/archive_storage.dart';
import 'package:mekuru/features/archive/domain/repositories/i_local_archive_repository.dart';
import 'package:path/path.dart' as p;

class ArchiveTransferProgress {
  final double progress;
  final String message;

  const ArchiveTransferProgress(this.progress, this.message);
}

typedef ArchiveTransferProgressCallback = void Function(
  ArchiveTransferProgress progress,
);

class _ExportSingleArgs {
  final String destinationPath;
  final String manifestJson;
  final String comicMediaDir;
  final SendPort sendPort;

  _ExportSingleArgs(
    this.destinationPath,
    this.manifestJson,
    this.comicMediaDir,
    this.sendPort,
  );
}

class _ExportFullArgs {
  final String destinationPath;
  final String manifestJson;
  final String baseMediaDir;
  final List<String> archiveIds;
  final SendPort sendPort;

  _ExportFullArgs(
    this.destinationPath,
    this.manifestJson,
    this.baseMediaDir,
    this.archiveIds,
    this.sendPort,
  );
}

class _ExtractArgs {
  final String zipFilePath;
  final String stagingDir;
  final SendPort sendPort;

  _ExtractArgs(this.zipFilePath, this.stagingDir, this.sendPort);
}

Future<void> _exportSingleInIsolate(_ExportSingleArgs args) async {
  final encoder = ZipFileEncoder();
  encoder.create(args.destinationPath);
  try {
    encoder.addArchiveFile(
      ArchiveFile.string('manifest.json', args.manifestJson),
    );

    final dir = Directory(args.comicMediaDir);
    if (dir.existsSync()) {
      final files = dir.listSync(recursive: true).whereType<File>().toList();
      final total = files.length;
      int current = 0;

      for (final file in files) {
        final relativePath = p.relative(file.path, from: args.comicMediaDir);
        final zipPath = 'media/${relativePath.replaceAll('\\', '/')}';
        await encoder.addFile(file, zipPath);

        current++;
        if (total > 0 && (current % 5 == 0 || current == total)) {
          args.sendPort.send({
            'progress': current / total,
            'message': '壓縮圖檔中: $current / $total',
          });
        }
      }
    }
  } finally {
    await encoder.close();
  }
}

Future<void> _exportFullInIsolate(_ExportFullArgs args) async {
  final encoder = ZipFileEncoder();
  encoder.create(args.destinationPath);
  try {
    encoder.addArchiveFile(
      ArchiveFile.string('manifest.json', args.manifestJson),
    );

    final files = <File>[];
    for (final archiveId in args.archiveIds) {
      final comicDir = Directory(p.join(args.baseMediaDir, archiveId));
      if (comicDir.existsSync()) {
        files.addAll(
          comicDir.listSync(recursive: true).whereType<File>(),
        );
      }
    }

    final total = files.length;
    int current = 0;
    for (final file in files) {
      final relativePath = p.relative(file.path, from: args.baseMediaDir);
      final zipPath = 'media/${relativePath.replaceAll('\\', '/')}';
      await encoder.addFile(file, zipPath);

      current++;
      if (total > 0 && (current % 10 == 0 || current == total)) {
        args.sendPort.send({
          'progress': current / total,
          'message': '壓縮圖檔中: $current / $total',
        });
      }
    }
  } finally {
    await encoder.close();
  }
}

Future<String> _extractArchiveToStagingInIsolate(_ExtractArgs args) async {
  final inputStream = InputFileStream(args.zipFilePath);
  try {
    final archive = ZipDecoder().decodeStream(inputStream);
    final stagingBase = p.normalize(args.stagingDir);
    String manifestJson = '';

    final total = archive.files.length;
    int current = 0;

    for (final file in archive.files) {
      current++;
      if (total > 0 && (current % 10 == 0 || current == total)) {
        args.sendPort.send({
          'progress': current / total,
          'message': '解壓縮中: $current / $total',
        });
      }

      if (!file.isFile) continue;

      if (file.name == 'manifest.json') {
        manifestJson = utf8.decode(file.content as List<int>);
      } else if (file.name.startsWith('media/')) {
        final relativePath = file.name.substring(6);
        final segments =
            relativePath.split('/').where((s) => s.isNotEmpty).toList();
        if (segments.isEmpty) continue;

        final outPath = p.normalize(p.joinAll([stagingBase, 'media', ...segments]));
        if (!p.isWithin(stagingBase, outPath)) {
          throw Exception('封存檔包含非法路徑: ${file.name}');
        }

        final outFile = File(outPath);
        outFile.parent.createSync(recursive: true);
        final outStream = OutputFileStream(outPath);
        try {
          file.writeContent(outStream);
        } finally {
          await outStream.close();
        }
      }
    }

    return manifestJson;
  } finally {
    await inputStream.close();
  }
}

/// 純領域封存打包與還原服務：專責 `.mekuru_comic`（單本）與 `.mekuru_archive`（全書庫）。
///
/// 設計保證：
/// 1. 不持有任何 UI 或 Riverpod 狀態，透過 [ArchiveTransferProgressCallback] 回報進度。
/// 2. 封存檔具備 `schemaVersion` 驗證，僅打包純淨漫畫 metadata 與媒體檔（含封面），不混入易變的下載任務狀態。
/// 3. 匯入先解壓至暫存目錄驗證完成後才提交至正式目錄，失敗時自動清理暫存。
class ArchivePackageService {
  static const int currentSchemaVersion = 1;
  static const String kindSingleComic = 'single_comic';
  static const String kindFullArchive = 'full_archive';

  final ILocalArchiveRepository _archiveRepo;
  final IArchiveMediaStorage _mediaStorage;

  ArchivePackageService({
    required ILocalArchiveRepository archiveRepository,
    required IArchiveMediaStorage mediaStorage,
  })  : _archiveRepo = archiveRepository,
        _mediaStorage = mediaStorage;

  String _generateSafeFilename(String baseName, String extension) {
    final now = DateTime.now();
    final timestamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final safeTitle = baseName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    return '${safeTitle}_$timestamp.$extension';
  }

  Future<Result<File, Failure>> exportSingleComic(
    String archiveId,
    String destinationDirectory, {
    ArchiveTransferProgressCallback? onProgress,
  }) async {
    onProgress?.call(const ArchiveTransferProgress(0.0, '準備單本漫畫...'));

    final comic = await _archiveRepo.getComic(archiveId);
    if (comic == null) {
      return const Error(LocalComicNotFoundFailure());
    }

    final destinationPath = p.join(
      destinationDirectory,
      _generateSafeFilename(comic.title, 'mekuru_comic'),
    );
    final comicMediaDir = await _mediaStorage.getComicDirectoryPath(archiveId);

    final manifestJson = jsonEncode({
      'schemaVersion': currentSchemaVersion,
      'kind': kindSingleComic,
      'exportedAt': DateTime.now().toIso8601String(),
      'comic': comic.toJson(),
    });

    final receivePort = ReceivePort();
    receivePort.listen((message) {
      if (message is Map<String, dynamic> && message.containsKey('progress')) {
        onProgress?.call(
          ArchiveTransferProgress(
            (message['progress'] as num).toDouble(),
            message['message'] as String,
          ),
        );
      }
    });

    try {
      await compute(
        _exportSingleInIsolate,
        _ExportSingleArgs(
          destinationPath,
          manifestJson,
          comicMediaDir,
          receivePort.sendPort,
        ),
      );
      onProgress?.call(const ArchiveTransferProgress(1.0, '匯出完成'));
      return Success(File(destinationPath));
    } catch (e) {
      return Error(BackupFailure(e.toString()));
    } finally {
      receivePort.close();
    }
  }

  Future<Result<LocalComicEntity, Failure>> importSingleComic(
    String zipFilePath, {
    ArchiveTransferProgressCallback? onProgress,
  }) async {
    onProgress?.call(const ArchiveTransferProgress(0.0, '讀取封存檔...'));

    final baseMediaDir = await _mediaStorage.getBaseDirectoryPath();
    final stagingDir = Directory(
      p.join(baseMediaDir, '.staging_${DateTime.now().microsecondsSinceEpoch}'),
    );
    await stagingDir.create(recursive: true);

    final receivePort = ReceivePort();
    receivePort.listen((message) {
      if (message is Map<String, dynamic> && message.containsKey('progress')) {
        onProgress?.call(
          ArchiveTransferProgress(
            (message['progress'] as num).toDouble() * 0.9,
            message['message'] as String,
          ),
        );
      }
    });

    try {
      final manifestJson = await compute(
        _extractArchiveToStagingInIsolate,
        _ExtractArgs(zipFilePath, stagingDir.path, receivePort.sendPort),
      );

      if (manifestJson.isEmpty) {
        return const Error(RestoreFailure('無效的封存檔（缺少 manifest.json）'));
      }

      final manifest = jsonDecode(manifestJson) as Map<String, dynamic>;
      _validateManifest(manifest, expectedKind: kindSingleComic);

      final comicMap = manifest['comic'] as Map<String, dynamic>?;
      if (comicMap == null) {
        return const Error(RestoreFailure('封存檔格式錯誤（缺少 comic 資訊）'));
      }
      final comic = LocalComicEntity.fromJson(comicMap);

      onProgress?.call(const ArchiveTransferProgress(0.95, '寫入本地書庫...'));

      final stagedMediaDir = Directory(p.join(stagingDir.path, 'media'));
      final targetComicDir =
          Directory(await _mediaStorage.getComicDirectoryPath(comic.archiveId));

      if (await targetComicDir.exists()) {
        await targetComicDir.delete(recursive: true);
      }
      if (await stagedMediaDir.exists()) {
        await stagedMediaDir.rename(targetComicDir.path);
      }

      await _archiveRepo.saveComic(comic);
      onProgress?.call(const ArchiveTransferProgress(1.0, '匯入完成'));
      return Success(comic);
    } catch (e) {
      return Error(RestoreFailure(e.toString()));
    } finally {
      receivePort.close();
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
    }
  }

  Future<Result<File, Failure>> exportFullArchive(
    String destinationDirectory, {
    ArchiveTransferProgressCallback? onProgress,
  }) async {
    onProgress?.call(const ArchiveTransferProgress(0.0, '讀取本地書庫資料...'));

    final comics = await _archiveRepo.getAllComics();
    final destinationPath = p.join(
      destinationDirectory,
      _generateSafeFilename('MekuruBackup', 'mekuru_archive'),
    );
    final baseMediaDir = await _mediaStorage.getBaseDirectoryPath();

    final manifestJson = jsonEncode({
      'schemaVersion': currentSchemaVersion,
      'kind': kindFullArchive,
      'exportedAt': DateTime.now().toIso8601String(),
      'comics': comics.map((c) => c.toJson()).toList(growable: false),
    });

    final receivePort = ReceivePort();
    receivePort.listen((message) {
      if (message is Map<String, dynamic> && message.containsKey('progress')) {
        onProgress?.call(
          ArchiveTransferProgress(
            (message['progress'] as num).toDouble(),
            message['message'] as String,
          ),
        );
      }
    });

    try {
      await compute(
        _exportFullInIsolate,
        _ExportFullArgs(
          destinationPath,
          manifestJson,
          baseMediaDir,
          comics.map((c) => c.archiveId).toList(growable: false),
          receivePort.sendPort,
        ),
      );
      onProgress?.call(const ArchiveTransferProgress(1.0, '書庫匯出完成'));
      return Success(File(destinationPath));
    } catch (e) {
      return Error(BackupFailure(e.toString()));
    } finally {
      receivePort.close();
    }
  }

  Future<Result<int, Failure>> importFullArchive(
    String zipFilePath, {
    ArchiveTransferProgressCallback? onProgress,
  }) async {
    onProgress?.call(const ArchiveTransferProgress(0.0, '準備解壓縮書庫...'));

    final baseMediaDir = await _mediaStorage.getBaseDirectoryPath();
    final stagingDir = Directory(
      p.join(baseMediaDir, '.staging_${DateTime.now().microsecondsSinceEpoch}'),
    );
    await stagingDir.create(recursive: true);

    final receivePort = ReceivePort();
    receivePort.listen((message) {
      if (message is Map<String, dynamic> && message.containsKey('progress')) {
        onProgress?.call(
          ArchiveTransferProgress(
            (message['progress'] as num).toDouble() * 0.9,
            message['message'] as String,
          ),
        );
      }
    });

    try {
      final manifestJson = await compute(
        _extractArchiveToStagingInIsolate,
        _ExtractArgs(zipFilePath, stagingDir.path, receivePort.sendPort),
      );

      if (manifestJson.isEmpty) {
        return const Error(RestoreFailure('無效的書庫封存檔（缺少 manifest.json）'));
      }

      final manifest = jsonDecode(manifestJson) as Map<String, dynamic>;
      _validateManifest(manifest, expectedKind: kindFullArchive);

      final comicsRaw = manifest['comics'] as List<dynamic>?;
      if (comicsRaw == null) {
        return const Error(RestoreFailure('書庫封存檔格式錯誤（缺少 comics 清單）'));
      }

      final comics = comicsRaw
          .map((e) => LocalComicEntity.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);

      onProgress?.call(const ArchiveTransferProgress(0.95, '註冊書庫資料...'));

      for (final comic in comics) {
        final stagedComicDir =
            Directory(p.join(stagingDir.path, 'media', comic.archiveId));
        final targetComicDir = Directory(
          await _mediaStorage.getComicDirectoryPath(comic.archiveId),
        );

        if (await targetComicDir.exists()) {
          await targetComicDir.delete(recursive: true);
        }
        if (await stagedComicDir.exists()) {
          await stagedComicDir.rename(targetComicDir.path);
        }

        await _archiveRepo.saveComic(comic);
      }

      onProgress?.call(const ArchiveTransferProgress(1.0, '書庫匯入完成'));
      return Success(comics.length);
    } catch (e) {
      return Error(RestoreFailure(e.toString()));
    } finally {
      receivePort.close();
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
    }
  }

  void _validateManifest(
    Map<String, dynamic> manifest, {
    required String expectedKind,
  }) {
    final version = manifest['schemaVersion'];
    if (version != currentSchemaVersion) {
      throw Exception('不支援的封存檔版本: $version');
    }
    final kind = manifest['kind'];
    if (kind != expectedKind) {
      throw Exception('封存檔類型不符: 預期 $expectedKind，實際 $kind');
    }
  }
}

final archivePackageServiceProvider = Provider<ArchivePackageService>((ref) {
  final archiveRepo = ref.watch(localArchiveRepositoryProvider);
  final mediaStorage = ref.watch(archiveMediaStorageProvider);
  return ArchivePackageService(
    archiveRepository: archiveRepo,
    mediaStorage: mediaStorage,
  );
});
