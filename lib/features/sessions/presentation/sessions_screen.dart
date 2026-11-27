import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../rooms/models/room_models.dart';
import '../../rooms/providers/rooms_provider.dart';
import '../models/session_models.dart';
import '../providers/sessions_provider.dart';

class SessionsScreen extends ConsumerWidget {
  const SessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionsState = ref.watch(sessionsControllerProvider);
    final rooms = ref.watch(roomsControllerProvider).rooms;

    return RefreshIndicator(
      onRefresh: () =>
          ref.read(sessionsControllerProvider.notifier).loadSessions(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          FilledButton.icon(
            key: const Key('open_create_session_button'),
            onPressed: rooms.isEmpty
                ? null
                : () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) => _CreateSessionSheet(rooms: rooms),
                    );
                  },
            icon: const Icon(Icons.play_circle_outline_rounded),
            label: const Text('Khởi tạo Ca học / Phòng thi mới (+15p điểm danh)'),
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Ca đang mở')),
              ButtonSegment(value: false, label: Text('Tất cả lịch sử')),
            ],
            selected: {sessionsState.activeOnly},
            onSelectionChanged: (set) {
              ref
                  .read(sessionsControllerProvider.notifier)
                  .setActiveOnly(set.first);
            },
          ),
          const SizedBox(height: 12),
          if (sessionsState.isLoading && sessionsState.sessions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (sessionsState.displayedSessions.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Hiện không có phiên học nào trong danh mục này.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            for (final s in sessionsState.displayedSessions) ...[
              _SessionCard(
                session: s,
                roomName: rooms
                        .where((r) => r.matchesRoomId(s.roomId))
                        .firstOrNull
                        ?.name ??
                    'Phòng ${s.roomId.length > 8 ? s.roomId.substring(0, 8) : s.roomId}',
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _SessionCard extends ConsumerWidget {
  const _SessionCard({
    required this.session,
    required this.roomName,
  });

  final RoomSessionModel session;
  final String roomName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startFmt = DateFormat('HH:mm dd/MM').format(session.startedAt);
    final deadlineFmt = session.checkinDeadline != null
        ? DateFormat('HH:mm').format(session.checkinDeadline!)
        : '--:--';

    return Card(
      key: Key('session_card_${session.id}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  session.mode == 'EXAM'
                      ? Icons.assignment_late_outlined
                      : Icons.co_present_outlined,
                  color: const Color(0xFF1D4ED8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$roomName · ${session.mode}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Chip(
                  label: Text(
                    session.isActive ? 'ĐANG MỞ' : 'ĐÃ ĐÓNG',
                    style: const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Bắt đầu: $startFmt · Hạn điểm danh đúng giờ: $deadlineFmt',
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: Key('view_attendance_${session.id}'),
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) => _AttendanceSheet(
                        sessionId: session.id,
                        roomName: roomName,
                      ),
                    );
                  },
                  icon: const Icon(Icons.groups_outlined, size: 17),
                  label: const Text('Danh sách điểm danh'),
                ),
                if (session.isActive)
                  FilledButton.tonalIcon(
                    key: Key('close_session_${session.id}'),
                    onPressed: () async {
                      final err = await ref
                          .read(sessionsControllerProvider.notifier)
                          .endSession(session.id);
                      if (err != null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(err)),
                        );
                      }
                    },
                    icon: const Icon(Icons.stop_circle_outlined, size: 17),
                    label: const Text('Đóng ca học'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateSessionSheet extends ConsumerStatefulWidget {
  const _CreateSessionSheet({required this.rooms});

  final List<RoomModel> rooms;

  @override
  ConsumerState<_CreateSessionSheet> createState() =>
      _CreateSessionSheetState();
}

class _CreateSessionSheetState extends ConsumerState<_CreateSessionSheet> {
  late String _selectedRoomId;
  String _selectedMode = 'LECTURE';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selectedRoomId = widget.rooms.first.id;
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    final err =
        await ref.read(sessionsControllerProvider.notifier).openNewSession(
              roomId: _selectedRoomId,
              mode: _selectedMode,
            );
    if (!mounted) return;
    setState(() => _submitting = false);

    Navigator.of(context).pop();
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Mở phiên học mới',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _selectedRoomId,
            decoration: const InputDecoration(labelText: 'Chọn phòng học'),
            items: [
              for (final r in widget.rooms)
                DropdownMenuItem(value: r.id, child: Text(r.name)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _selectedRoomId = val);
              }
            },
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'LECTURE', label: Text('Giờ học (LECTURE)')),
              ButtonSegment(value: 'EXAM', label: Text('Phòng thi (EXAM)')),
            ],
            selected: {_selectedMode},
            onSelectionChanged: (set) {
              setState(() => _selectedMode = set.first);
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('confirm_create_session_button'),
            onPressed: _submitting ? null : _submit,
            child: const Text('Bắt đầu ca học'),
          ),
        ],
      ),
    );
  }
}

class _AttendanceSheet extends ConsumerWidget {
  const _AttendanceSheet({
    required this.sessionId,
    required this.roomName,
  });

  final String sessionId;
  final String roomName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attAsync = ref.watch(sessionAttendanceProvider(sessionId));

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: attAsync.when(
        data: (records) {
          final onTime = records.where((r) => !r.isLate).length;
          final lateCount = records.where((r) => r.isLate).length;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Điểm danh RFID · $roomName',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tổng: ${records.length} SV · Đúng giờ: $onTime · Đi muộn: $lateCount',
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 12),
              if (records.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Chưa có sinh viên nào quẹt thẻ điểm danh trong phiên này.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: records.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final rec = records[idx];
                      final tStr =
                          DateFormat('HH:mm:ss').format(rec.checkedInAt);
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          rec.isLate
                              ? Icons.schedule_rounded
                              : Icons.check_circle_outline_rounded,
                          color: rec.isLate
                              ? const Color(0xFFB45309)
                              : const Color(0xFF047857),
                        ),
                        title: Text(
                          'Thẻ UID: ${rec.rfidUid ?? "N/A"}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          'Mã SV: ${rec.studentId.length > 8 ? rec.studentId.substring(0, 8) : rec.studentId} · Quẹt lúc $tStr',
                        ),
                        trailing: Text(
                          rec.isLate ? 'Đi muộn' : 'Đúng giờ',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: rec.isLate
                                ? const Color(0xFFB45309)
                                : const Color(0xFF047857),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
        loading: () => const Padding(
          padding: EdgeInsets.all(28),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(20),
          child: Text('Lỗi tải điểm danh: $err'),
        ),
      ),
    );
  }
}
