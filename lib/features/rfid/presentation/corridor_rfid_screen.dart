import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/rfid_models.dart';
import '../providers/rfid_provider.dart';

class CorridorRfidScreen extends ConsumerWidget {
  const CorridorRfidScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rfidState = ref.watch(rfidControllerProvider);
    final role = ref.watch(authControllerProvider).user?.role ?? CampusRole.student;
    final canManage = role.canManageRfid;

    const filters = [
      ('all', 'Tất cả'),
      ('pending', 'Chờ duyệt'),
      ('approved', 'Đã kích hoạt'),
      ('rejected', 'Từ chối'),
    ];

    return RefreshIndicator(
      onRefresh: () => ref.read(rfidControllerProvider.notifier).loadRequests(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${rfidState.pendingCount}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFB45309),
                          ),
                        ),
                        const Text(
                          'Thẻ chờ duyệt',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${rfidState.approvedCount}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF047857),
                          ),
                        ),
                        const Text(
                          'Đã đồng bộ OLED',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              try {
                final uid =
                    await ref.read(rfidControllerProvider.notifier).simulateScan();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Đã mô phỏng quẹt thẻ $uid tại Corridor Node ESP32!',
                      ),
                    ),
                  );
                }
              } catch (err) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(err.toString())),
                  );
                }
              }
            },
            icon: const Icon(Icons.contactless_outlined, size: 18),
            label: const Text('Mô phỏng quẹt thẻ lạ tại Hành lang'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final (val, label) = filters[idx];
                return ChoiceChip(
                  label: Text(label, style: const TextStyle(fontSize: 12)),
                  selected: rfidState.filter == val,
                  onSelected: (_) {
                    ref.read(rfidControllerProvider.notifier).setFilter(val);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (rfidState.isLoading && rfidState.requests.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (rfidState.filteredRequests.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Không có yêu cầu đăng ký thẻ RFID nào.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            for (final req in rfidState.filteredRequests) ...[
              _RfidRequestCard(
                request: req,
                canManage: canManage,
                onApprove: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (_) => _ApproveCardSheet(request: req),
                  );
                },
                onReject: () async {
                  final err = await ref
                      .read(rfidControllerProvider.notifier)
                      .reject(
                        requestId: req.requestId,
                        reason: 'Từ chối từ ứng dụng di động SmartCampus',
                      );
                  if (err != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(err)),
                    );
                  }
                },
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _RfidRequestCard extends StatelessWidget {
  const _RfidRequestCard({
    required this.request,
    required this.canManage,
    required this.onApprove,
    required this.onReject,
  });

  final CardRegistrationRequestModel request;
  final bool canManage;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final isPending = request.status == 'pending';
    final isApproved = request.status == 'approved';

    return Card(
      key: Key('rfid_card_${request.requestId}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.nfc_rounded, color: Color(0xFF1D4ED8)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    request.cardUid,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Chip(
                  label: Text(
                    isPending
                        ? 'Chờ duyệt'
                        : isApproved
                            ? 'Đã duyệt'
                            : 'Từ chối',
                    style: const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Node MAC: ${request.macAddress ?? "24:6F:28:AA:BB:CC"}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            if (request.assignedUserName != null &&
                request.assignedUserName!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Người dùng: ${request.assignedUserName}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF047857),
                  ),
                ),
              ),
            if (isPending && canManage) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onReject,
                      child: const Text('Từ chối'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: Key('rfid_open_approve_${request.requestId}'),
                      onPressed: onApprove,
                      child: const Text('Gán & Duyệt thẻ'),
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

class _ApproveCardSheet extends ConsumerStatefulWidget {
  const _ApproveCardSheet({required this.request});

  final CardRegistrationRequestModel request;

  @override
  ConsumerState<_ApproveCardSheet> createState() => _ApproveCardSheetState();
}

class _ApproveCardSheetState extends ConsumerState<_ApproveCardSheet> {
  final _fullNameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  String _selectedRole = 'student';
  bool _submitting = false;

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _usernameCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmApprove() async {
    if (_fullNameCtrl.text.trim().isEmpty) return;
    setState(() => _submitting = true);
    final err = await ref.read(rfidControllerProvider.notifier).approve(
          requestId: widget.request.requestId,
          fullName: _fullNameCtrl.text,
          username: _usernameCtrl.text,
          role: _selectedRole,
        );
    if (!mounted) return;
    setState(() => _submitting = false);

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err ??
              'Đã duyệt thẻ ${widget.request.cardUid} và đồng bộ xuống Edge Gateway!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Phê duyệt thẻ ${widget.request.cardUid}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('rfid_fullname_input'),
            controller: _fullNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Họ và tên chủ thẻ',
              hintText: 'Ví dụ: Nguyễn Văn An',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('rfid_username_input'),
            controller: _usernameCtrl,
            decoration: const InputDecoration(
              labelText: 'Mã SV / Username (tùy chọn)',
              hintText: 'Ví dụ: ct070101',
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'student', label: Text('Sinh viên')),
              ButtonSegment(value: 'lecturer', label: Text('Giảng viên')),
              ButtonSegment(value: 'admin', label: Text('Admin')),
            ],
            selected: {_selectedRole},
            onSelectionChanged: (set) {
              setState(() => _selectedRole = set.first);
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('rfid_confirm_approve_button'),
            onPressed: _submitting ? null : _confirmApprove,
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Xác nhận Duyệt & Gửi tới OLED'),
          ),
        ],
      ),
    );
  }
}
