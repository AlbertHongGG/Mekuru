import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/features/search/data/repositories/search_history_repository.dart';

class _MemBox implements ILocalStorage<dynamic> {
  final Map<String, dynamic> _data = {};
  @override
  dynamic get(String id) => _data[id];
  @override
  List<dynamic> getAll() => _data.values.toList();
  @override
  List<String> get keys => _data.keys.toList();
  @override
  Future<void> put(String id, dynamic item) async => _data[id] = item;
  @override
  Future<void> delete(String id) async => _data.remove(id);
  @override
  Future<void> deleteAll(List<String> ids) async {
    for (final id in ids) {
      _data.remove(id);
    }
  }

  @override
  Future<void> clear() async => _data.clear();
  @override
  Stream<dynamic> watch(String id) => const Stream.empty();
  @override
  Stream<void> watchAll() => const Stream.empty();
}

void main() {
  group('SearchHistoryRepository', () {
    test('normalizes, deduplicates, promotes to top, enforces maxEntries, removes, and clears',
        () async {
      final repo = SearchHistoryRepository(_MemBox(), maxEntries: 3);

      expect(repo.getAll(), isEmpty);
      expect(await repo.record('   '), isEmpty);

      await repo.record('  One   Piece ');
      await repo.record('Naruto');
      await repo.record('Bleach');
      expect(repo.getAll(), ['Bleach', 'Naruto', 'One Piece']);

      // Re-recording moves existing entry to top without duplicating
      await repo.record('One Piece');
      expect(repo.getAll(), ['One Piece', 'Bleach', 'Naruto']);

      // Exceeding maxEntries drops oldest
      await repo.record('Dragon Ball');
      expect(repo.getAll(), ['Dragon Ball', 'One Piece', 'Bleach']);

      await repo.remove('One Piece');
      expect(repo.getAll(), ['Dragon Ball', 'Bleach']);

      await repo.clear();
      expect(repo.getAll(), isEmpty);
    });
  });
}
