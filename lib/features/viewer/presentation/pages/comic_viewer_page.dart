import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mekuru/core/cache/comic_image_pipeline.dart';
import 'package:mekuru/core/data/providers/repository_providers.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/presentation/providers/comic_details_provider.dart';
import 'package:mekuru/features/comic/presentation/widgets/chapter_list_bottom_sheet.dart';
import 'package:mekuru/features/viewer/domain/services/viewer_preload_scheduler.dart';
import 'package:mekuru/features/viewer/presentation/coordinators/viewer_gesture_coordinator.dart';
import 'package:mekuru/features/viewer/presentation/providers/comic_viewer_provider.dart';
import 'package:mekuru/features/viewer/presentation/widgets/viewer_bottom_bar.dart';
import 'package:mekuru/features/viewer/presentation/widgets/viewer_gesture_layer.dart';
import 'package:mekuru/features/viewer/presentation/widgets/viewer_top_bar.dart';
import 'package:mekuru/features/viewer/presentation/widgets/webtoon_viewport.dart';

class ComicViewerPage extends ConsumerStatefulWidget {
  final String providerId;
  final String comicId;
  final String chapterId;

  const ComicViewerPage({
    super.key,
    required this.providerId,
    required this.comicId,
    required this.chapterId,
  });

  @override
  ConsumerState<ComicViewerPage> createState() => _ComicViewerPageState();
}

class _ComicViewerPageState extends ConsumerState<ComicViewerPage> {
  bool _showUI = false;
  bool _initialized = false;

  final ValueNotifier<int> _currentIndexNotifier = ValueNotifier<int>(0);
  final WebtoonViewportController _viewportController =
      WebtoonViewportController();
  late final ViewerGestureCoordinator _gestureCoordinator;
  late final ViewerPreloadScheduler _preloadScheduler;
  late final ComicViewerNotifier _notifier;

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.imageCache.maximumSizeBytes =
        250 * 1024 * 1024; // 250MB
    PaintingBinding.instance.imageCache.maximumSize = 100;

    _gestureCoordinator = ViewerGestureCoordinator(onToggleUI: _toggleUI);
    _preloadScheduler = ViewerPreloadScheduler();

    final arg = (
      providerId: widget.providerId,
      comicId: widget.comicId,
      chapterId: widget.chapterId
    );
    _notifier = ref.read(comicViewerProvider(arg).notifier);
  }

  @override
  void dispose() {
    _preloadScheduler.dispose();
    ComicImagePipeline.instance.resetSession();
    _currentIndexNotifier.dispose();
    super.dispose();
  }

  void _toggleUI() {
    setState(() {
      _showUI = !_showUI;
    });
  }

  void _showChapterList() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Consumer(
          builder: (context, ref, child) {
            final detailsArg =
                (providerId: widget.providerId, comicId: widget.comicId);
            final currentDetailsState =
                ref.watch(comicDetailsProvider(detailsArg));

            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              padding: const EdgeInsets.only(top: 24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SafeArea(
                child: ChapterListBottomSheet(
                  providerId: widget.providerId,
                  comicId: widget.comicId,
                  chapters: currentDetailsState.displayChapters,
                  lastReadChapterId: widget.chapterId,
                  readChapterIds:
                      currentDetailsState.interaction?.readChapterIds ?? [],
                  isSortDescending:
                      currentDetailsState.isChapterSortDescending,
                  onToggleSort: () => ref
                      .read(comicDetailsProvider(detailsArg).notifier)
                      .toggleChapterSort(),
                  onChapterTap: (chapter) {
                    Navigator.pop(context);
                    _navigateToChapter(chapter.id);
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _preloadNextChapter(String nextChapterId) async {
    try {
      final repo = ref.read(comicRepositoryProvider);
      final result = await repo.getChapterImages(
        widget.providerId,
        widget.comicId,
        nextChapterId,
      );
      final nextPages = result.getOrThrow();
      if (nextPages.isEmpty || !mounted) return;

      final registry = ref.read(providerRegistryProvider);
      final provider = registry.getProvider(widget.providerId);
      final preloadCount = nextPages.length < 3 ? nextPages.length : 3;
      for (int i = 0; i < preloadCount; i++) {
        await ComicImagePipeline.instance.preloadImage(
          provider: provider,
          url: nextPages[i].imageUrl,
          primeMemory: false,
        );
      }
    } catch (e) {
      debugPrint('[ComicViewerPage] Failed to preload next chapter: $e');
    }
  }

  void _navigateToChapter(String chapterId) {
    _gestureCoordinator.reset();
    _viewportController.saveNow();
    _preloadScheduler.dispose();
    ComicImagePipeline.instance.resetSession();
    context.pushReplacement(
        '/viewer/${widget.providerId}/${widget.comicId}/$chapterId');
  }

  @override
  Widget build(BuildContext context) {
    final arg = (
      providerId: widget.providerId,
      comicId: widget.comicId,
      chapterId: widget.chapterId
    );
    final state = ref.watch(comicViewerProvider(arg));

    if (!_initialized && state.pages.isNotEmpty) {
      _initialized = true;
      final startIdx =
          state.initialPosition.clampedTo(state.pages.length).pageIndex;
      _currentIndexNotifier.value = startIdx;

      try {
        final registry = ref.read(providerRegistryProvider);
        final provider = registry.getProvider(widget.providerId);
        final mediaSize = MediaQuery.sizeOf(context);
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final targetDecodeWidth =
            ComicImagePipeline.computeTargetDecodeWidth(mediaSize.width, dpr);

        _preloadScheduler.start(
          provider: provider,
          pages: state.pages,
          initialIndex: startIdx,
          viewportHeight: mediaSize.height,
          targetDecodeWidth: targetDecodeWidth,
          onApproachChapterEnd: state.nextChapterId != null
              ? () => _preloadNextChapter(state.nextChapterId!)
              : null,
        );
      } catch (e) {
        debugPrint('[ComicViewerPage] Failed to start preloader: $e');
      }
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 全域手勢層：區分慣性煞停與靜止點擊，並確保空白區、載入中與錯誤畫面皆可切換選單
          Positioned.fill(
            child: ViewerGestureLayer(
              coordinator: _gestureCoordinator,
              child: _buildReaderBody(state),
            ),
          ),

          ViewerTopBar(
            isVisible: _showUI,
            comicTitle: state.comicTitle,
            chapterTitle: state.chapterTitle,
            onMenuPressed: _showChapterList,
          ),

          ViewerBottomBar(
            isVisible: _showUI,
            currentIndexNotifier: _currentIndexNotifier,
            totalPages: state.pages.length,
            hasPages: state.pages.isNotEmpty,
            onPrevChapter: state.prevChapterId != null
                ? () => _navigateToChapter(state.prevChapterId!)
                : null,
            onNextChapter: state.nextChapterId != null
                ? () => _navigateToChapter(state.nextChapterId!)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildReaderBody(ComicViewerState state) {
    if (state.isLoading && state.pages.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (state.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '錯誤: ${state.error}',
            style: const TextStyle(color: Colors.white),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return WebtoonViewport(
      pages: state.pages,
      providerId: widget.providerId,
      initialPosition: state.initialPosition,
      controller: _viewportController,
      onScrollBraked: _gestureCoordinator.onScrollBraked,
      onPageHeightMeasured: _preloadScheduler.reportPageHeight,
      onVisibleIndexChanged: (newIndex) {
        _currentIndexNotifier.value = newIndex;
        _preloadScheduler.updateWindow(currentIndex: newIndex);
      },
      onSaveProgress: (position) {
        _notifier.updateProgress(position);
      },
    );
  }
}
