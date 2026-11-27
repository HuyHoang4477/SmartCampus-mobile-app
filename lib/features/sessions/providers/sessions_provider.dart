import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../data/sessions_repository.dart';
import '../models/session_models.dart';

class SessionsState {
  const SessionsState({
    this.sessions = const [],
    this.isLoading = false,
    this.activeOnly = true,
    this.errorMessage,
  });

  final List<RoomSessionModel> sessions;
  final bool isLoading;
  final bool activeOnly;
  final String? errorMessage;

  List<RoomSessionModel> get displayedSessions {
    if (!activeOnly) return sessions;
    return sessions.where((s) => s.isActive).toList();
  }

  SessionsState copyWith({
    List<RoomSessionModel>? sessions,
    bool? isLoading,
    bool? activeOnly,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SessionsState(
      sessions: sessions ?? this.sessions,
      isLoading: isLoading ?? this.isLoading,
      activeOnly: activeOnly ?? this.activeOnly,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SessionsController extends StateNotifier<SessionsState> {
  SessionsController({required SessionsRepository repository})
      : _repository = repository,
        super(const SessionsState());

  final SessionsRepository _repository;

  Future<void> loadSessions() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _repository.getSessions(activeOnly: false);
      state = state.copyWith(
        sessions: list,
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

  void setActiveOnly(bool activeOnly) {
    state = state.copyWith(activeOnly: activeOnly);
  }

  Future<String?> openNewSession({
    required String roomId,
    required String mode,
  }) async {
    try {
      final created = await _repository.createSession(
        roomId: roomId,
        mode: mode,
      );
      state = state.copyWith(
        sessions: [created, ...state.sessions],
      );
      return null;
    } catch (err) {
      return extractDioErrorMessage(err);
    }
  }

  Future<String?> endSession(String sessionId) async {
    try {
      final closed = await _repository.closeSession(sessionId);
      state = state.copyWith(
        sessions: state.sessions
            .map((s) => s.id == sessionId ? closed : s)
            .toList(),
      );
      return null;
    } catch (err) {
      return extractDioErrorMessage(err);
    }
  }
}

final sessionsControllerProvider =
    StateNotifierProvider<SessionsController, SessionsState>((ref) {
  final ctrl = SessionsController(
    repository: ref.watch(sessionsRepositoryProvider),
  );
  unawaited(ctrl.loadSessions());
  return ctrl;
});

final sessionAttendanceProvider =
    FutureProvider.autoDispose.family<List<AttendanceRecordModel>, String>(
  (ref, sessionId) {
    return ref.watch(sessionsRepositoryProvider).getSessionAttendance(sessionId);
  },
);
