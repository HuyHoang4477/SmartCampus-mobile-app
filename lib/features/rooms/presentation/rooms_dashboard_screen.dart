import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/campus_ws_service.dart';
import '../../../core/theme/campus_theme.dart';
import '../models/room_models.dart';
import '../providers/rooms_provider.dart';

class RoomsDashboardScreen extends ConsumerWidget {
  const RoomsDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roomsState = ref.watch(roomsControllerProvider);
    final wsConnectedAsync = ref.watch(wsConnectedStreamProvider);
    final wsConnected = wsConnectedAsync.valueOrNull ?? false;

    final filters = ['ALL', ...FsmModeStyle.allModes];

    return RefreshIndicator(
      onRefresh: () => ref.read(roomsControllerProvider.notifier).loadAll(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          _RealtimeBanner(wsConnected: wsConnected),
          const SizedBox(height: 12),
          _KpiSummaryGrid(state: roomsState),
          const SizedBox(height: 14),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final f = filters[idx];
                final isSelected = roomsState.modeFilter == f;
                final label = f == 'ALL' ? 'Tất cả phòng' : f;
                return ChoiceChip(
                  key: Key('room_filter_$f'),
                  label: Text(label, style: const TextStyle(fontSize: 12)),
                  selected: isSelected,
                  onSelected: (_) {
                    ref.read(roomsControllerProvider.notifier).setModeFilter(f);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (roomsState.errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                roomsState.errorMessage!,
                style: const TextStyle(fontSize: 12.5, color: Color(0xFF991B1B)),
              ),
            ),
          ],
          if (roomsState.isLoading && roomsState.rooms.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (roomsState.filteredRooms.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.meeting_room_outlined,
                      size: 40,
                      color: Color(0xFF94A3B8),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Không có phòng học nào khớp bộ lọc hiện tại.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () {
                        ref.read(roomsControllerProvider.notifier).loadAll();
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Tải lại danh sách'),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final room in roomsState.filteredRooms) ...[
              _RoomCard(
                room: room,
                onTap: () => context.push('/rooms/${room.id}'),
              ),
              const SizedBox(height: 10),
            ],
          if (roomsState.recentEvents.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Sự kiện & Cảnh báo gần đây',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < roomsState.recentEvents.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor:
                            roomsState.recentEvents[i].tone == 'amber'
                                ? const Color(0xFFFEF3C7)
                                : const Color(0xFFDBEAFE),
                        child: Icon(
                          roomsState.recentEvents[i].tone == 'amber'
                              ? Icons.warning_amber_rounded
                              : Icons.sensors_rounded,
                          size: 17,
                          color: roomsState.recentEvents[i].tone == 'amber'
                              ? const Color(0xFFB45309)
                              : const Color(0xFF1D4ED8),
                        ),
                      ),
                      title: Text(
                        roomsState.recentEvents[i].title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        roomsState.recentEvents[i].description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text(
                        roomsState.recentEvents[i].time,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RealtimeBanner extends StatelessWidget {
  const _RealtimeBanner({required this.wsConnected});

  final bool wsConnected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: wsConnected ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color:
              wsConnected ? const Color(0xFFA7F3D0) : const Color(0xFFFDE68A),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: wsConnected
                  ? const Color(0xFF10B981)
                  : const Color(0xFFF59E0B),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              wsConnected
                  ? 'LIVE · Đã kết nối kênh WebSocket /ws/campus'
                  : 'Đang kết nối lại kênh thời gian thực /ws/campus...',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: wsConnected
                    ? const Color(0xFF065F46)
                    : const Color(0xFF92400E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiSummaryGrid extends StatelessWidget {
  const _KpiSummaryGrid({required this.state});

  final RoomsState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                label: 'Tổng phòng',
                value: '${state.rooms.length}',
                icon: Icons.domain_outlined,
                accent: const Color(0xFF1D4ED8),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiTile(
                label: 'Cần chú ý',
                value: '${state.warningCount}',
                icon: Icons.warning_amber_rounded,
                accent: state.warningCount > 0
                    ? const Color(0xFFDC2626)
                    : const Color(0xFF059669),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                label: 'Đang vận hành',
                value: '${state.activeCount}',
                icon: Icons.bolt_rounded,
                accent: const Color(0xFF059669),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiTile(
                label: 'ESP32 Online',
                value: '${state.onlineDevicesCount}/${state.devices.length}',
                icon: Icons.memory_rounded,
                accent: const Color(0xFF4F46E5),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: accent.withValues(alpha: 0.12),
              child: Icon(icon, size: 19, color: accent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF64748B),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({
    required this.room,
    required this.onTap,
  });

  final RoomModel room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = FsmModeStyle.of(room.mode);
    final tempStr = room.temperature != null
        ? '${room.temperature!.toStringAsFixed(1)}°C'
        : '--°C';
    final humStr = room.humidity != null
        ? '${room.humidity!.toStringAsFixed(0)}%'
        : '--%';
    final co2Str =
        room.co2 != null ? '${room.co2!.toStringAsFixed(0)} ppm' : '-- ppm';

    return Card(
      key: Key('room_card_${room.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: style.background,
                    child: Icon(style.icon, size: 19, color: style.foreground),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.name,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          room.locationSubtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: style.background,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      style.mode,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: style.foreground,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _ReadingPill(
                    icon: Icons.thermostat_outlined,
                    text: tempStr,
                  ),
                  _ReadingPill(
                    icon: Icons.water_drop_outlined,
                    text: humStr,
                  ),
                  _ReadingPill(
                    icon: Icons.co2_rounded,
                    text: co2Str,
                  ),
                  _ReadingPill(
                    icon: Icons.groups_outlined,
                    text: '${room.occupancy} người',
                  ),
                ],
              ),
              const Divider(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _ActuatorChip(
                    icon: Icons.air_rounded,
                    label: room.fanOn ? 'Quạt: BẬT' : 'Quạt: TẮT',
                    active: room.fanOn,
                  ),
                  _ActuatorChip(
                    icon: room.doorLocked
                        ? Icons.lock_rounded
                        : Icons.lock_open_rounded,
                    label: room.doorLocked ? 'Cửa: KHÓA' : 'Cửa: MỞ',
                    active: !room.doorLocked,
                  ),
                  _ActuatorChip(
                    icon: Icons.smoke_free_rounded,
                    label: room.displaySmoke,
                    active: !room.isWarning,
                    isAlert: room.isWarning,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReadingPill extends StatelessWidget {
  const _ReadingPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: const Color(0xFF475569)),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E293B),
          ),
        ),
      ],
    );
  }
}

class _ActuatorChip extends StatelessWidget {
  const _ActuatorChip({
    required this.icon,
    required this.label,
    required this.active,
    this.isAlert = false,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool isAlert;

  @override
  Widget build(BuildContext context) {
    final bg = isAlert
        ? const Color(0xFFFEE2E2)
        : active
            ? const Color(0xFFE0F2FE)
            : const Color(0xFFF1F5F9);
    final fg = isAlert
        ? const Color(0xFFB91C1C)
        : active
            ? const Color(0xFF0369A1)
            : const Color(0xFF475569);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
