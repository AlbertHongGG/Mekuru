import 'package:flutter/foundation.dart';

/// 單一漫畫來源在本次全域搜尋中的執行階段。
enum ProviderSlotPhase {
  /// 尚未啟動
  idle,

  /// 請求進行中
  loading,

  /// 已取得結果且尚有下一頁
  succeeded,

  /// 查詢成功但無任何符合結果
  empty,

  /// 請求發生錯誤（可單獨重試）
  failed,

  /// 已取得結果且所有分頁已耗盡
  exhausted,
}

/// 單一來源在全域搜尋中的唯讀狀態快照。
@immutable
class ProviderSlotState {
  final String providerId;
  final String providerName;
  final ProviderSlotPhase phase;
  final int loadedCount;
  final bool hasNext;
  final String? errorMessage;

  const ProviderSlotState({
    required this.providerId,
    required this.providerName,
    this.phase = ProviderSlotPhase.idle,
    this.loadedCount = 0,
    this.hasNext = false,
    this.errorMessage,
  });

  bool get isLoading => phase == ProviderSlotPhase.loading;
  bool get isFailed => phase == ProviderSlotPhase.failed;
  bool get isEmpty => phase == ProviderSlotPhase.empty;
  bool get hasResults => loadedCount > 0;
  bool get isFinished =>
      phase == ProviderSlotPhase.succeeded ||
      phase == ProviderSlotPhase.empty ||
      phase == ProviderSlotPhase.failed ||
      phase == ProviderSlotPhase.exhausted;

  ProviderSlotState copyWith({
    ProviderSlotPhase? phase,
    int? loadedCount,
    bool? hasNext,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ProviderSlotState(
      providerId: providerId,
      providerName: providerName,
      phase: phase ?? this.phase,
      loadedCount: loadedCount ?? this.loadedCount,
      hasNext: hasNext ?? this.hasNext,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
