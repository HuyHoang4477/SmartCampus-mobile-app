import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/campus_ws_service.dart';
import '../../../core/network/dio_client.dart';
import '../data/rfid_repository.dart';
import '../models/rfid_models.dart';

class RfidState {
  const RfidState({
    this.requests = const [],
    this.isLoading = false,
    this.filter = 'all',
    this.errorMessage,
  });

  final List<CardRegistrationRequestModel> requests;
  final bool isLoading;
  final String filter;
  final String? errorMessage;

  List<CardRegistrationRequestModel> get filteredRequests {
    if (filter == 'all') return requests;
    return requests.where((r) => r.status == filter).toList();
  }

  int get pendingCount => requests.where((r) => r.status == 'pending').length;
  int get approvedCount => requests.where((r) => r.status == 'approved').length;

  RfidState copyWith({
    List<CardRegistrationRequestModel>? requests,
    bool? isLoading,
    String? filter,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RfidState(
      requests: requests ?? this.requests,
      isLoading: isLoading ?? this.isLoading,
      filter: filter ?? this.filter,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class RfidController extends StateNotifier<RfidState> {
  RfidController({
    required RfidRepository repository,
    required CampusWsClient wsClient,
  })  : _repository = repository,
        _wsClient = wsClient,
        super(const RfidState()) {
    _wsSub = _wsClient.messages.listen((msg) {
      final t = (msg['type'] ?? '').toString();
      if (t == 'card_registration_request' ||
          t == 'card_registration_approved' ||
          t == 'card_registration_rejected') {
        unawaited(loadRequests(silent: true));
      }
    });
  }

  final RfidRepository _repository;
  final CampusWsClient _wsClient;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  Future<void> loadRequests({bool silent = false}) async {
    if (!silent) {
      state = state.copyWith(isLoading: true, clearError: true);
    }
    try {
      final list = await _repository.getRegistrationRequests();
      state = state.copyWith(
        requests: list,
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

  void setFilter(String filter) {
    state = state.copyWith(filter: filter);
  }

  Future<String?> approve({
    required String requestId,
    required String fullName,
    required String username,
    required String role,
  }) async {
    try {
      final updated = await _repository.approveCard(
        requestId: requestId,
        fullName: fullName,
        username: username,
        role: role,
      );
      state = state.copyWith(
        requests: state.requests
            .map((r) => r.requestId == requestId ? updated : r)
            .toList(),
      );
      return null;
    } catch (err) {
      return extractDioErrorMessage(err);
    }
  }

  Future<String?> reject({
    required String requestId,
    String? reason,
  }) async {
    try {
      final updated = await _repository.rejectCard(
        requestId: requestId,
        reason: reason,
      );
      state = state.copyWith(
        requests: state.requests
            .map((r) => r.requestId == requestId ? updated : r)
            .toList(),
      );
      return null;
    } catch (err) {
      return extractDioErrorMessage(err);
    }
  }

  Future<String> simulateScan() async {
    final uid = await _repository.simulateCorridorScan();
    await loadRequests(silent: true);
    return uid;
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }
}

final rfidControllerProvider =
    StateNotifierProvider<RfidController, RfidState>((ref) {
  final ctrl = RfidController(
    repository: ref.watch(rfidRepositoryProvider),
    wsClient: ref.watch(campusWsClientProvider),
  );
  unawaited(ctrl.loadRequests());
  return ctrl;
});
