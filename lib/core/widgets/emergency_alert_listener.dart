import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/auth/models/user_model.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/hitl/models/recommendation_model.dart';
import '../../features/hitl/providers/hitl_provider.dart';
import '../network/campus_ws_service.dart';

/// Wraps authenticated screens to surface immediate in-app emergency modals
/// whenever Backend broadcasts `system_alert` or `send_alert` over `/ws/campus`.
class EmergencyAlertListener extends ConsumerStatefulWidget {
  const EmergencyAlertListener({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  ConsumerState<EmergencyAlertListener> createState() =>
      _EmergencyAlertListenerState();
}

class _EmergencyAlertListenerState
    extends ConsumerState<EmergencyAlertListener> {
  StreamSubscription<Map<String, dynamic>>? _sub;
  String? _lastShownAlertId;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_attachListener);
  }

  void _attachListener() {
    final ws = ref.read(campusWsClientProvider);
    _sub = ws.messages.listen((msg) {
      if (!mounted || _dialogOpen) return;
      final type = (msg['type'] ?? '').toString();

      Map<String, dynamic>? alertData;
      if (type == 'system_alert') {
        alertData = msg['alert'] is Map<String, dynamic>
            ? msg['alert'] as Map<String, dynamic>
            : msg;
      } else if (type == 'ai_recommendation' &&
          (msg['tool_name'] ?? '').toString().toLowerCase() == 'send_alert') {
        alertData = msg;
      }

      if (alertData == null) return;
      final id = (alertData['id'] ?? alertData['recommendation_id'] ?? '')
          .toString();
      if (id.isNotEmpty && id == _lastShownAlertId) return;
      _lastShownAlertId = id;

      final message = (alertData['message'] ??
              alertData['reason'] ??
              'Cảnh báo khẩn cấp từ SmartCampus AI Agent')
          .toString();
      final status = (alertData['status'] ?? 'pending').toString();

      _showEmergencyDialog(
        recId: id,
        message: message,
        status: status,
      );
    });
  }

  Future<void> _showEmergencyDialog({
    required String recId,
    required String message,
    required String status,
  }) async {
    _dialogOpen = true;
    final role =
        ref.read(authControllerProvider).user?.role ?? CampusRole.student;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.crisis_alert_rounded,
          color: Color(0xFFDC2626),
          size: 36,
        ),
        title: const Text('Cảnh báo Vận hành Khẩn cấp'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đóng'),
          ),
          if (status == 'pending' &&
              recId.isNotEmpty &&
              role.canApproveHitl)
            FilledButton(
              key: const Key('emergency_dialog_approve_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
              ),
              onPressed: () async {
                Navigator.of(ctx).pop();
                final rec = RecommendationModel(
                  id: recId,
                  toolName: 'send_alert',
                  toolParams: const {},
                  status: 'pending',
                  createdAt: DateTime.now(),
                );
                await ref
                    .read(hitlControllerProvider.notifier)
                    .reviewRecommendation(
                      rec: rec,
                      action: 'approve',
                      notes: 'Approved via Mobile Emergency Popup',
                    );
              },
              child: const Text('Xác nhận & Duyệt'),
            ),
        ],
      ),
    );
    _dialogOpen = false;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
