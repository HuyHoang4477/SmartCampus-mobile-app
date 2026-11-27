import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/recommendation_model.dart';
import '../providers/hitl_provider.dart';

class HitlCenterScreen extends ConsumerWidget {
  const HitlCenterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hitlState = ref.watch(hitlControllerProvider);
    final user = ref.watch(authControllerProvider).user;
    final role = user?.role ?? CampusRole.student;

    const filterTabs = [
      ('all', 'Tất cả'),
      ('pending', 'Chờ duyệt'),
      ('approved', 'Đã duyệt'),
      ('auto_approved', 'Autopilot'),
      ('rejected', 'Từ chối'),
    ];

    return RefreshIndicator(
      onRefresh: () => ref.read(hitlControllerProvider.notifier).loadAll(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    key: const Key('hitl_autopilot_switch'),
                    contentPadding: EdgeInsets.zero,
                    secondary: CircleAvatar(
                      backgroundColor: hitlState.hitlEnabled
                          ? const Color(0xFFD1FAE5)
                          : const Color(0xFFFEF3C7),
                      child: Icon(
                        hitlState.hitlEnabled
                            ? Icons.verified_user_outlined
                            : Icons.bolt_rounded,
                        color: hitlState.hitlEnabled
                            ? const Color(0xFF047857)
                            : const Color(0xFFB45309),
                      ),
                    ),
                    title: Text(
                      hitlState.hitlEnabled
                          ? 'HITL: Phê duyệt thủ công'
                          : 'Autopilot: Tự động thực thi',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      role.canToggleAutopilot
                          ? (hitlState.hitlEnabled
                              ? 'Mọi khuyến nghị phần cứng cần người vận hành xác nhận.'
                              : 'AI tự động chạy các lệnh độ tin cậy >= 0.8.')
                          : 'Chỉ Quản trị viên (Admin) mới được bật/tắt Autopilot.',
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: hitlState.hitlEnabled,
                    onChanged: (!role.canToggleAutopilot ||
                            hitlState.isTogglingHitl)
                        ? null
                        : (_) async {
                            final err = await ref
                                .read(hitlControllerProvider.notifier)
                                .toggleHitlMode();
                            if (err != null && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(err)),
                              );
                            }
                          },
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final err = await ref
                            .read(hitlControllerProvider.notifier)
                            .triggerSimulatedAlert();
                        if (err != null && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(err)),
                          );
                        }
                      },
                      icon: const Icon(Icons.notification_important_outlined,
                          size: 17),
                      label: const Text('Mô phỏng đề xuất send_alert'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filterTabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final (keyVal, label) = filterTabs[idx];
                final labelWithCount = keyVal == 'pending'
                    ? '$label (${hitlState.pendingCount})'
                    : label;
                return ChoiceChip(
                  label:
                      Text(labelWithCount, style: const TextStyle(fontSize: 12)),
                  selected: hitlState.statusFilter == keyVal,
                  onSelected: (_) {
                    ref
                        .read(hitlControllerProvider.notifier)
                        .setStatusFilter(keyVal);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (hitlState.isLoading && hitlState.items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (hitlState.filteredItems.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'Chưa có khuyến nghị AI nào trong danh mục này.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            for (final rec in hitlState.filteredItems) ...[
              _RecommendationCard(
                rec: rec,
                canApprove: role.canApproveHitl,
                onOpenDetail: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (_) => RecommendationDetailSheet(
                      recommendation: rec,
                      canApprove: role.canApproveHitl,
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.rec,
    required this.canApprove,
    required this.onOpenDetail,
  });

  final RecommendationModel rec;
  final bool canApprove;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('HH:mm dd/MM').format(rec.createdAt);
    final statusBadge = _statusColors(rec.status);

    return Card(
      key: Key('rec_card_${rec.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenDetail,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: rec.isHighPriority
                        ? const Color(0xFFFEE2E2)
                        : const Color(0xFFDBEAFE),
                    child: Icon(
                      rec.isHighPriority
                          ? Icons.priority_high_rounded
                          : Icons.auto_fix_high_rounded,
                      size: 18,
                      color: rec.isHighPriority
                          ? const Color(0xFFB91C1C)
                          : const Color(0xFF1D4ED8),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rec.toolName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${rec.roomId != null ? "Phòng ${rec.roomId!.length > 8 ? rec.roomId!.substring(0, 8) : rec.roomId}" : "Toàn trường"} · $timeStr',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusBadge.bg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      statusBadge.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusBadge.fg,
                      ),
                    ),
                  ),
                ],
              ),
              if (rec.reason != null && rec.reason!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  rec.reason!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF334155),
                  ),
                ),
              ],
              if (rec.isPending && canApprove) ...[
                const SizedBox(height: 10),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Chạm để kiểm tra tham số & phê duyệt',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: Color(0xFF1D4ED8),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  ({String label, Color bg, Color fg}) _statusColors(String st) {
    switch (st) {
      case 'approved':
        return (
          label: 'ĐÃ DUYỆT',
          bg: const Color(0xFFD1FAE5),
          fg: const Color(0xFF047857),
        );
      case 'auto_approved':
        return (
          label: 'AUTOPILOT',
          bg: const Color(0xFFDBEAFE),
          fg: const Color(0xFF1D4ED8),
        );
      case 'rejected':
        return (
          label: 'TỪ CHỐI',
          bg: const Color(0xFFFEE2E2),
          fg: const Color(0xFFB91C1C),
        );
      case 'stale':
      case 'blocked':
        return (
          label: 'BỊ CHẶN EDGE',
          bg: const Color(0xFFF1F5F9),
          fg: const Color(0xFF475569),
        );
      default:
        return (
          label: 'CHỜ DUYỆT',
          bg: const Color(0xFFFEF3C7),
          fg: const Color(0xFFB45309),
        );
    }
  }
}

class RecommendationDetailSheet extends ConsumerStatefulWidget {
  const RecommendationDetailSheet({
    required this.recommendation,
    required this.canApprove,
    super.key,
  });

  final RecommendationModel recommendation;
  final bool canApprove;

  @override
  ConsumerState<RecommendationDetailSheet> createState() =>
      _RecommendationDetailSheetState();
}

class _RecommendationDetailSheetState
    extends ConsumerState<RecommendationDetailSheet> {
  final _notesCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitDecision(String action) async {
    setState(() => _submitting = true);
    final res = await ref
        .read(hitlControllerProvider.notifier)
        .reviewRecommendation(
          rec: widget.recommendation,
          action: action,
          notes: _notesCtrl.text,
        );
    if (!mounted) return;
    setState(() => _submitting = false);

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor:
            res.ok ? const Color(0xFF047857) : const Color(0xFFB91C1C),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rec = widget.recommendation;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final params = rec.visibleParams;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Khuyến nghị AI · ${rec.toolName}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              rec.reason ?? 'AI ReAct Agent phân tích ngữ cảnh và đề xuất công cụ.',
              style: const TextStyle(fontSize: 13.5, color: Color(0xFF334155)),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tham số thực thi (Consent Integrity Bound):',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  if (params.isEmpty)
                    const Text(
                      '(Không có tham số phụ)',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    )
                  else
                    for (final e in params.entries)
                      Text(
                        '• ${e.key}: ${e.value}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                        ),
                      ),
                  if (rec.expectedMode != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '• expected_mode: ${rec.expectedMode}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                  if (rec.payloadHash != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '• payload_hash: ${rec.payloadHash!.substring(0, rec.payloadHash!.length > 16 ? 16 : rec.payloadHash!.length)}...',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (rec.isPending && widget.canApprove) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú kiểm toán (tùy chọn)',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('hitl_reject_button'),
                      onPressed:
                          _submitting ? null : () => _submitDecision('reject'),
                      child: const Text('Từ chối'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('hitl_approve_button'),
                      onPressed:
                          _submitting ? null : () => _submitDecision('approve'),
                      child: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Phê duyệt & Chạy'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
