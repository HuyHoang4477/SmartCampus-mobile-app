import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/campus_ws_service.dart';
import '../../../core/theme/campus_theme.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../telemetry/telemetry_chart_widget.dart';
import '../models/room_models.dart';
import '../providers/rooms_provider.dart';

class RoomDetailScreen extends ConsumerStatefulWidget {
  const RoomDetailScreen({
    required this.roomId,
    super.key,
  });

  final String roomId;

  @override
  ConsumerState<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends ConsumerState<RoomDetailScreen> {
  bool _busyActuator = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(campusWsClientProvider).subscribeRoom(widget.roomId);
    });
  }

  @override
  void dispose() {
    try {
      ref.read(campusWsClientProvider).unsubscribeRoom(widget.roomId);
    } catch (_) {}
    super.dispose();
  }

  Future<void> _runControlAction(Future<String?> Function() action) async {
    setState(() => _busyActuator = true);
    final err = await action();
    if (!mounted) return;
    setState(() => _busyActuator = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: const Color(0xFFB91C1C),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final roomsState = ref.watch(roomsControllerProvider);
    final authState = ref.watch(authControllerProvider);
    final statsAsync = ref.watch(roomTelemetryStatsProvider(widget.roomId));

    final room = roomsState.rooms
        .where((r) => r.matchesRoomId(widget.roomId))
        .firstOrNull;
    final role = authState.user?.role ?? CampusRole.student;
    final canControl = role.canControlRoom;

    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết phòng học')),
        body: const Center(child: Text('Không tìm thấy dữ liệu phòng học.')),
      );
    }

    final modeStyle = FsmModeStyle.of(room.mode);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              room.name,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(
              room.locationSubtitle,
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: () {
              ref.read(roomsControllerProvider.notifier).loadAll();
              ref.invalidate(roomTelemetryStatsProvider(widget.roomId));
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: modeStyle.background,
                    child: Icon(
                      modeStyle.icon,
                      color: modeStyle.foreground,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chế độ FSM: ${modeStyle.mode}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: modeStyle.foreground,
                          ),
                        ),
                        Text(
                          modeStyle.label,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_busyActuator)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!canControl)
            Container(
              key: const Key('student_readonly_banner'),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    color: Color(0xFFB45309),
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tài khoản Sinh viên: Chỉ xem thông số phòng học, không có quyền chuyển đổi FSM hoặc bật/tắt thiết bị.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF92400E)),
                    ),
                  ),
                ],
              ),
            ),
          _SensorGrid(room: room),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Điều khiển Cơ cấu Chấp hành (ESP32)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    key: const Key('fan_switch_tile'),
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.air_rounded),
                    title: const Text('Quạt thông gió DC'),
                    subtitle: Text(room.fanOn ? 'Đang BẬT' : 'Đang TẮT'),
                    value: room.fanOn,
                    onChanged: (!canControl || _busyActuator)
                        ? null
                        : (val) => _runControlAction(
                              () => ref
                                  .read(roomsControllerProvider.notifier)
                                  .toggleFan(room.id, val),
                            ),
                  ),
                  const Divider(height: 8),
                  SwitchListTile(
                    key: const Key('door_switch_tile'),
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      room.doorLocked
                          ? Icons.lock_rounded
                          : Icons.lock_open_rounded,
                    ),
                    title: const Text('Chốt khóa cửa Servo'),
                    subtitle: Text(
                      room.doorLocked ? 'Đang KHÓA chốt' : 'Đang MỞ khóa',
                    ),
                    value: room.doorLocked,
                    onChanged: (!canControl || _busyActuator)
                        ? null
                        : (val) => _runControlAction(
                              () => ref
                                  .read(roomsControllerProvider.notifier)
                                  .toggleDoor(room.id, val),
                            ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Chuyển đổi Trạng thái Phòng (7 chế độ FSM)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in FsmModeStyle.allModes)
                        Builder(
                          builder: (context) {
                            final st = FsmModeStyle.of(m);
                            final isCurrent = room.mode == m;
                            final blockedByLock =
                                room.mode == 'LOCK' && m == 'EMERGENCY';
                            return ChoiceChip(
                              key: Key('fsm_chip_$m'),
                              avatar: Icon(
                                st.icon,
                                size: 16,
                                color: st.foreground,
                              ),
                              label: Text(m),
                              selected: isCurrent,
                              onSelected: (!canControl ||
                                      _busyActuator ||
                                      isCurrent ||
                                      blockedByLock)
                                  ? null
                                  : (_) => _runControlAction(
                                        () => ref
                                            .read(
                                              roomsControllerProvider.notifier,
                                            )
                                            .changeRoomMode(room.id, m),
                                      ),
                            );
                          },
                        ),
                    ],
                  ),
                  if (room.mode == 'LOCK')
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Quy tắc FR-FSM-03: Phòng đang ở chế độ LOCK (không có người) nên không bị ghi đè bởi EMERGENCY.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          TelemetryChartCard(roomId: room.id),
          const SizedBox(height: 14),
          statsAsync.when(
            data: (stats) {
              if (stats == null) return const SizedBox.shrink();
              return _StatsAndTimelineSection(stats: stats);
            },
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _SensorGrid extends StatelessWidget {
  const _SensorGrid({required this.room});

  final RoomModel room;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        label: 'Nhiệt độ',
        value: room.temperature != null
            ? '${room.temperature!.toStringAsFixed(1)}°C'
            : '--°C',
        icon: Icons.thermostat_rounded,
      ),
      (
        label: 'Độ ẩm',
        value: room.humidity != null
            ? '${room.humidity!.toStringAsFixed(0)}%'
            : '--%',
        icon: Icons.water_drop_outlined,
      ),
      (
        label: 'Nồng độ CO₂',
        value: room.co2 != null
            ? '${room.co2!.toStringAsFixed(0)} ppm'
            : '-- ppm',
        icon: Icons.co2_rounded,
      ),
      (
        label: 'Hiện diện (Dual IR)',
        value: '${room.occupancy} người',
        icon: Icons.groups_rounded,
      ),
    ];

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _SensorBox(item: items[0])),
            const SizedBox(width: 10),
            Expanded(child: _SensorBox(item: items[1])),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _SensorBox(item: items[2])),
            const SizedBox(width: 10),
            Expanded(child: _SensorBox(item: items[3])),
          ],
        ),
      ],
    );
  }
}

class _SensorBox extends StatelessWidget {
  const _SensorBox({
    required this.item,
  });

  final ({String label, String value, IconData icon}) item;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(item.icon, size: 20, color: const Color(0xFF1D4ED8)),
            const SizedBox(height: 8),
            Text(
              item.value,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsAndTimelineSection extends StatelessWidget {
  const _StatsAndTimelineSection({required this.stats});

  final RoomTelemetryStats stats;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Thống kê Chuỗi thời gian (TimescaleDB)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Text(
              '• Nhiệt độ: Min ${stats.temperature.min}°C · TB ${stats.temperature.avg}°C · Max ${stats.temperature.max}°C',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 4),
            Text(
              '• CO₂: Min ${stats.co2.min} · TB ${stats.co2.avg} · Max ${stats.co2.max} ppm',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 4),
            Text(
              '• Vào / Ra cửa: +${stats.totalIn} lượt vào · -${stats.totalOut} lượt ra (Hiện tại: ${stats.currentOccupancy})',
              style: const TextStyle(fontSize: 12.5),
            ),
            if (stats.fsmHistory.isNotEmpty) ...[
              const Divider(height: 22),
              const Text(
                'Nhật ký chuyển trạng thái gần nhất',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (final h in stats.fsmHistory)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${h.time} · ',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          h.text,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
