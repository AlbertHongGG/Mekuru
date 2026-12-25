/// 分頁瀏覽／搜尋流的嚴格生命週期有限狀態機（FSM）。
enum FeedStatus {
  /// 剛建立，尚未發起初始載入（或尚未輸入搜尋關鍵字）
  initial,

  /// 首次載入中（畫面尚無可顯示資料）
  initialLoading,

  /// 資料就緒，可瀏覽並允許自動預載下一頁
  ready,

  /// 下拉重新整理中（保留現有列表於畫面，不清空閃爍）
  refreshing,

  /// 背景預載或載入下一頁中（不影響既有清單）
  loadingMore,

  /// 首次載入失敗（畫面無資料，呈現全畫面錯誤與重試）
  initialFailure,

  /// 載入下一頁失敗（完整保留既有清單，於頁尾呈現局部重試）
  appendFailure,

  /// 已達尾端（無更多資料可載入）
  exhausted,
}
