import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/features/archive/data/providers/local_provider.dart';
import 'package:mekuru/features/archive/data/repositories/local_archive_repository.dart';
import 'package:mekuru/features/archive/domain/repositories/i_local_archive_repository.dart';
import 'package:mekuru/features/library/data/repositories/user_interaction_repository.dart';

final localInteractionSyncServiceProvider =
    Provider<LocalInteractionSyncService>((ref) {
  final archiveRepo = ref.watch(localArchiveRepositoryProvider);
  final interactionRepo = ref.watch(userInteractionRepositoryProvider);
  final service = LocalInteractionSyncService(archiveRepo, interactionRepo);
  ref.onDispose(service.dispose);
  return service;
});

class LocalInteractionSyncService {
  final ILocalArchiveRepository _archiveRepo;
  final UserInteractionRepository _interactionRepo;
  StreamSubscription<ArchiveChangeEvent>? _subscription;

  LocalInteractionSyncService(this._archiveRepo, this._interactionRepo) {
    _init();
  }

  void _init() {
    _subscription = _archiveRepo.watchChanges().listen((event) {
      if (event is ArchiveComicDeletedEvent) {
        _interactionRepo.deleteInteraction(
          providerId: LocalProvider.providerIdentifier,
          comicId: event.archiveId,
        );
      }
    });
  }

  void dispose() {
    _subscription?.cancel();
  }
}
