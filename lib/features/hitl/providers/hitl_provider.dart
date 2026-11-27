import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/campus_ws_service.dart';
import '../../../core/network/dio_client.dart';
import '../data/hitl_repository.dart';
import '../models/recommendation_model.dart';

class HitlState {
  const HitlState({
    this.items = const [],
    this.hitlEnabled = true,
    this.isLoading = false,
    this.isTogglingHitl = false,
    this.statusFilter = 'all',
    this.errorMessage,
  });

  final List<RecommendationModel> items;
  final bool hitlEnabled;
  final bool isLoading;
  final bool isTogglingHitl;
  final String statusFilter;
  final String? errorMessage;

  List<RecommendationModel> get filteredItems {
    if (statusFilter == 'all') return items;
    return items.where((r) => r.status == statusFilter).toList();
  }

  int get pendingCount => items.where((r) => r.isPending).length;

  HitlState copyWith({
    List<RecommendationModel>? items,
    bool? hitlEnabled,
    bool? isLoading,
    bool? isTogglingHitl,
    String? statusFilter,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HitlState(
      items: items ?? this.items,
      hitlEnabled: hitlEnabled ?? this.hitlEnabled,
      isLoading: isLoading ?? this.isLoading,
      isTogglingHitl: isTogglingHitl ?? this.isTogglingHitl,
      statusFilter: statusFilter ?? this.statusFilter,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class HitlController extends StateNotifier<HitlState> {
  HitlController({
    required HitlRepository repository,
    required CampusWsClient wsClient,
  })  : _repository = repository,
        _wsClient = wsClient,
        super(const HitlState()) {
    _wsSub = _wsClient.messages.listen(_onWsMessage);
  }

  final HitlRepository _repository;
  final CampusWsClient _wsClient;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  void _onWsMessage(Map<String, dynamic> msg) {
    final type = (msg['type'] ?? '').toString();
    if (type == 'hitl_status_changed' || type == 'hitl_status') {
      state = state.copyWith(hitlEnabled: msg['hitl_enabled'] == true);
      return;
    }

    if (type == 'ai_recommendation' || type == 'recommendation_created') {
      final raw = msg['recommendation'] is Map<String, dynamic>
          ? msg['recommendation'] as Map<String, dynamic>
          : msg;
      final incoming = RecommendationModel.fromJson(raw);
      if (incoming.id.isNotEmpty) {
        final next = [
          incoming,
          ...state.items.where((r) => r.id != incoming.id),
        ];
        state = state.copyWith(items: next);
      }
      return;
    }

    if (type == 'recommendation_result' ||
        type == 'recommendation_executed' ||
        type == 'tool_execution_dispatched') {
      final recId = (msg['recommendation_id'] ?? msg['id'] ?? '').toString();
      final nextStatus = (msg['status'] ?? 'approved').toString().toLowerCase();
      if (recId.isNotEmpty) {
        state = state.copyWith(
          items: state.items
              .map((r) => r.id == recId ? r.copyWith(status: nextStatus) : r)
              .toList(),
        );
      }
    }
  }

  Future<void> loadAll({bool silent = false}) async {
    if (!silent) {
      state = state.copyWith(isLoading: true, clearError: true);
    }
    try {
      final results = await Future.wait([
        _repository.getRecommendations(status: ''),
        _repository.getHitlStatus(),
      ]);
      state = state.copyWith(
        items: results[0] as List<RecommendationModel>,
        hitlEnabled: results[1] as bool,
        isLoading: false,
        clearError: true,
      );
    } catch (err) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: extractDioErrorMessage(err),
      );
    }
  }

  void setStatusFilter(String filter) {
    state = state.copyWith(statusFilter: filter);
  }

  Future<String?> toggleHitlMode() async {
    state = state.copyWith(isTogglingHitl: true);
    try {
      final nextVal = !state.hitlEnabled;
      final confirmed = await _repository.toggleHitl(enabled: nextVal);
      state = state.copyWith(
        hitlEnabled: confirmed,
        isTogglingHitl: false,
      );
      return null;
    } catch (err) {
      state = state.copyWith(isTogglingHitl: false);
      return extractDioErrorMessage(err);
    }
  }

  /// Executes approve/reject with Consent Integrity `payload_hash` verification
  /// and explicit handling of HTTP 409 (`APPROVAL_PAYLOAD_MISMATCH`) & Edge interlock states.
  Future<({bool ok, String message})> reviewRecommendation({
    required RecommendationModel rec,
    required String action,
    String? notes,
  }) async {
    try {
      final updated = await _repository.executeRecommendation(
        recId: rec.id,
        action: action,
        notes: notes,
        payloadHash: rec.payloadHash,
      );

      state = state.copyWith(
        items: state.items
            .map((r) => r.id == rec.id ? updated : r)
            .toList(),
      );

      if (updated.status == 'stale' || updated.status == 'blocked') {
        return (
          ok: false,
          message:
              'Edge Gateway đã chặn thực thi (${updated.status}): trạng thái vật lý của phòng đã thay đổi kể từ lúc đề xuất.',
        );
      }

      return (
        ok: true,
        message: action == 'approve'
            ? 'Đã phê duyệt và gửi lệnh thực thi ${rec.toolName}!'
            : 'Đã từ chối đề xuất ${rec.toolName}.',
      );
    } on DioException catch (dioErr) {
      if (dioErr.response?.statusCode == 409) {
        await loadAll(silent: true);
        return (
          ok: false,
          message:
              'Cảnh báo 409 (Consent Integrity): Nội dung lệnh cần duyệt đã thay đổi so với lúc hiển thị. Danh sách đã được làm mới, vui lòng kiểm tra lại!',
        );
      }
      return (ok: false, message: extractDioErrorMessage(dioErr));
    } catch (err) {
      return (ok: false, message: extractDioErrorMessage(err));
    }
  }

  Future<String?> triggerSimulatedAlert() async {
    try {
      final created = await _repository.simulateAlert();
      state = state.copyWith(
        items: [created, ...state.items.where((r) => r.id != created.id)],
      );
      return null;
    } catch (err) {
      return extractDioErrorMessage(err);
    }
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }
}

final hitlControllerProvider =
    StateNotifierProvider<HitlController, HitlState>((ref) {
  final ctrl = HitlController(
    repository: ref.watch(hitlRepositoryProvider),
    wsClient: ref.watch(campusWsClientProvider),
  );
  unawaited(ctrl.loadAll());
  return ctrl;
});
