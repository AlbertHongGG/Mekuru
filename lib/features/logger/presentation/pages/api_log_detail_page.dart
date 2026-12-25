import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/notifications/presentation/controllers/notification_controller.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/json_tree_viewer.dart';
import 'package:mekuru/features/logger/domain/models/api_log_entry.dart';
import 'package:mekuru/features/logger/presentation/widgets/log_inspector_header.dart';

/// API 互動日誌詳情畫面（1:1 對齊 EquityTracker `ApiLogDetailScreen`）。
///
/// - 無 AppBar 與外框看板，頂部 `LogInspectorHeader` 隨捲動自然移出
/// - 右上角複製按鈕複製「完整格式化 JSON 日誌（含 metadata、request、response 與 error）」
/// - 透過 `JsonTreeViewer` 展示結構化 `REQUEST` 與 `RESPONSE` 節點
class ApiLogDetailPage extends ConsumerStatefulWidget {
  final ApiLogEntry entry;

  const ApiLogDetailPage({
    super.key,
    required this.entry,
  });

  @override
  ConsumerState<ApiLogDetailPage> createState() => _ApiLogDetailPageState();
}

class _ApiLogDetailPageState extends ConsumerState<ApiLogDetailPage> {
  late Future<Map<String, dynamic>> _payloadFuture;

  @override
  void initState() {
    super.initState();
    _payloadFuture = widget.entry.resolvePayload();
  }

  @override
  void didUpdateWidget(covariant ApiLogDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.id != widget.entry.id) {
      _payloadFuture = widget.entry.resolvePayload();
    }
  }

  Future<void> _copyFullLog(Map<String, dynamic> payload) async {
    final prettyJson = const JsonEncoder.withIndent('  ').convert(payload);
    await Clipboard.setData(ClipboardData(text: prettyJson));
    ref.read(notificationProvider.notifier).showSuccess('已複製完整 API 日誌');
  }

  int? _extractStatusCode(dynamic response) {
    if (response is Map) {
      final code = response['statusCode'] ??
          response['status_code'] ??
          response['status'];
      if (code is int) return code;
      if (code is String) return int.tryParse(code);
    }
    return widget.entry.statusCode;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).primaryColor;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _payloadFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Text(
                  '讀取日誌失敗: ${snapshot.error}',
                  style: const TextStyle(fontFamily: 'Outfit'),
                ),
              );
            }

            final payload = snapshot.data ?? const <String, dynamic>{};
            final request = payload['request'];
            final response = payload['response'];
            final statusCode = _extractStatusCode(response);

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 12.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LogInspectorHeader(
                    entry: widget.entry,
                    statusCode: statusCode,
                    onCopyLog: () => _copyFullLog(payload),
                  ),
                  if (request != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        'REQUEST',
                        style: TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                          color: primary,
                        ),
                      ),
                    ),
                    JsonTreeViewer(
                      data: request,
                      isDark: isDark,
                      rootName: 'request',
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (response != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        'RESPONSE',
                        style: TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                          color: widget.entry.isError
                              ? const Color(0xFFEF4444)
                              : primary,
                        ),
                      ),
                    ),
                    JsonTreeViewer(
                      data: response,
                      isDark: isDark,
                      rootName: 'response',
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (request == null && response == null) ...[
                    JsonTreeViewer(data: payload, isDark: isDark),
                  ],
                  const SizedBox(height: 48),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
