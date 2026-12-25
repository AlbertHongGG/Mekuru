import 'dart:io';
import 'dart:typed_data';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:mekuru/core/data/local/models/local_comic_entity.dart';
import 'package:mekuru/features/archive/domain/models/archive_task.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

abstract class ILocalArchiveStorage {
  Future<void> saveComic(LocalComicEntity comic);
  Future<List<LocalComicEntity>> getAllComics();
  Future<LocalComicEntity?> getComic(String archiveId);
  Future<bool> hasComic(String archiveId);
  Future<void> deleteComic(String archiveId);
}

abstract class IArchiveTaskStorage {
  Future<void> saveTask(ArchiveTask task);
  Future<List<ArchiveTask>> getAllTasks();
  Future<void> deleteTask(String taskId);
}

abstract class IArchiveMediaStorage {
  Future<String> saveCover(String archiveId, Uint8List bytes);
  Future<String> savePage(
    String archiveId,
    String chapterId,
    int pageIndex,
    Uint8List bytes,
  );
  Future<List<String>> listChapterPages(String archiveId, String chapterId);
  Future<Uint8List?> readImage(String relativePath);
  Future<void> deleteComicMedia(String archiveId);
  Future<void> deleteChapterMedia(String archiveId, String chapterId);
  Future<String> getBaseDirectoryPath();
  Future<String> getComicDirectoryPath(String archiveId);
}

class HiveLocalArchiveStorage implements ILocalArchiveStorage {
  final Box<LocalComicEntity> _box;

  HiveLocalArchiveStorage(this._box);

  @override
  Future<void> saveComic(LocalComicEntity comic) async {
    await _box.put(comic.archiveId, comic);
  }

  @override
  Future<List<LocalComicEntity>> getAllComics() async {
    return _box.values.toList(growable: false);
  }

  @override
  Future<LocalComicEntity?> getComic(String archiveId) async {
    return _box.get(archiveId);
  }

  @override
  Future<bool> hasComic(String archiveId) async {
    return _box.containsKey(archiveId);
  }

  @override
  Future<void> deleteComic(String archiveId) async {
    await _box.delete(archiveId);
  }
}

class HiveArchiveTaskStorage implements IArchiveTaskStorage {
  final Box<ArchiveTask> _box;

  HiveArchiveTaskStorage(this._box);

  @override
  Future<void> saveTask(ArchiveTask task) async {
    await _box.put(task.taskId, task);
  }

  @override
  Future<List<ArchiveTask>> getAllTasks() async {
    return _box.values.toList(growable: false);
  }

  @override
  Future<void> deleteTask(String taskId) async {
    await _box.delete(taskId);
  }
}

class FileSystemArchiveMediaStorage implements IArchiveMediaStorage {
  final Future<Directory> Function()? _baseDirResolver;

  FileSystemArchiveMediaStorage({
    Future<Directory> Function()? baseDirResolver,
  }) : _baseDirResolver = baseDirResolver;

  static String detectImageExtension(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    if (bytes.length >= 4 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return 'gif';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    return 'jpg';
  }

  Future<Directory> _resolveBaseDir() async {
    final Directory archivesDir;
    if (_baseDirResolver != null) {
      archivesDir = await _baseDirResolver();
    } else {
      final appDir = await getApplicationDocumentsDirectory();
      archivesDir = Directory(p.join(appDir.path, 'archives'));
    }
    if (!await archivesDir.exists()) {
      await archivesDir.create(recursive: true);
    }
    return archivesDir;
  }

  @override
  Future<String> saveCover(String archiveId, Uint8List bytes) async {
    final base = await _resolveBaseDir();
    final comicDir = Directory(p.join(base.path, archiveId));
    if (!await comicDir.exists()) {
      await comicDir.create(recursive: true);
    }

    // 清理舊的不同副檔名封面避免殘留
    await for (final entity in comicDir.list(followLinks: false)) {
      if (entity is File && p.basenameWithoutExtension(entity.path) == 'cover') {
        await entity.delete();
      }
    }

    final ext = detectImageExtension(bytes);
    final relativePath = '$archiveId/cover.$ext';
    final file = File(p.join(comicDir.path, 'cover.$ext'));
    await file.writeAsBytes(bytes, flush: true);
    return relativePath;
  }

  @override
  Future<String> savePage(
    String archiveId,
    String chapterId,
    int pageIndex,
    Uint8List bytes,
  ) async {
    final base = await _resolveBaseDir();
    final chapterDir = Directory(p.join(base.path, archiveId, 'chapters', chapterId));
    if (!await chapterDir.exists()) {
      await chapterDir.create(recursive: true);
    }

    final ext = detectImageExtension(bytes);
    final fileName = '${pageIndex.toString().padLeft(3, '0')}.$ext';
    final relativePath = '$archiveId/chapters/$chapterId/$fileName';
    final file = File(p.join(chapterDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return relativePath;
  }

  @override
  Future<List<String>> listChapterPages(
    String archiveId,
    String chapterId,
  ) async {
    final base = await _resolveBaseDir();
    final chapterDir = Directory(p.join(base.path, archiveId, 'chapters', chapterId));
    if (!await chapterDir.exists()) {
      return const [];
    }

    final files = <File>[];
    await for (final entity in chapterDir.list(followLinks: false)) {
      if (entity is File) {
        files.add(entity);
      }
    }

    files.sort((a, b) {
      final aName = p.basenameWithoutExtension(a.path);
      final bName = p.basenameWithoutExtension(b.path);
      final aIdx = int.tryParse(aName) ?? 0;
      final bIdx = int.tryParse(bName) ?? 0;
      return aIdx.compareTo(bIdx);
    });

    return files
        .map((f) => '$archiveId/chapters/$chapterId/${p.basename(f.path)}')
        .toList(growable: false);
  }

  @override
  Future<Uint8List?> readImage(String relativePath) async {
    if (relativePath.isEmpty ||
        relativePath.startsWith('http://') ||
        relativePath.startsWith('https://')) {
      return null;
    }

    final base = await _resolveBaseDir();
    final normalizedBase = p.normalize(base.path);
    final segments = relativePath.split('/').where((s) => s.isNotEmpty).toList();
    final targetPath = p.normalize(p.joinAll([normalizedBase, ...segments]));

    if (!p.isWithin(normalizedBase, targetPath)) {
      return null;
    }

    final file = File(targetPath);
    if (!await file.exists()) {
      return null;
    }
    return file.readAsBytes();
  }

  @override
  Future<void> deleteComicMedia(String archiveId) async {
    final base = await _resolveBaseDir();
    final comicDir = Directory(p.join(base.path, archiveId));
    if (await comicDir.exists()) {
      await comicDir.delete(recursive: true);
    }
  }

  @override
  Future<void> deleteChapterMedia(String archiveId, String chapterId) async {
    final base = await _resolveBaseDir();
    final chapterDir = Directory(p.join(base.path, archiveId, 'chapters', chapterId));
    if (await chapterDir.exists()) {
      await chapterDir.delete(recursive: true);
    }
  }

  @override
  Future<String> getBaseDirectoryPath() async {
    final base = await _resolveBaseDir();
    return base.path;
  }

  @override
  Future<String> getComicDirectoryPath(String archiveId) async {
    final base = await _resolveBaseDir();
    return p.join(base.path, archiveId);
  }
}
