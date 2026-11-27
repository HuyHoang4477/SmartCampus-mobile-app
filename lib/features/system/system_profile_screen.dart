import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/network/dio_client.dart';
import '../auth/models/user_model.dart';
import '../auth/providers/auth_provider.dart';
import '../rooms/data/rooms_repository.dart';
import '../rooms/models/room_models.dart';
import '../rooms/providers/rooms_provider.dart';

class ServiceNodeStatus {
  const ServiceNodeStatus({
    required this.name,
    required this.port,
    required this.status,
  });

  final String name;
  final int port;
  final String status;

  bool get isHealthy =>
      status.toLowerCase() == 'online' || status.toLowerCase() == 'ready';

  factory ServiceNodeStatus.fromJson(
    Map<String, dynamic>? json, {
    required String fallbackName,
    required int fallbackPort,
  }) {
    return ServiceNodeStatus(
      name: (json?['name'] ?? fallbackName).toString(),
      port: (json?['port'] is int)
          ? json!['port'] as int
          : int.tryParse((json?['port'] ?? '$fallbackPort').toString()) ??
              fallbackPort,
      status: (json?['status'] ?? 'offline').toString(),
    );
  }
}

class SystemHealthModel {
  const SystemHealthModel({
    required this.edgeGateway,
    required this.aiService,
    required this.mqttBroker,
    required this.database,
  });

  final ServiceNodeStatus edgeGateway;
  final ServiceNodeStatus aiService;
  final ServiceNodeStatus mqttBroker;
  final ServiceNodeStatus database;

  factory SystemHealthModel.fromJson(Map<String, dynamic> json) {
    return SystemHealthModel(
      edgeGateway: ServiceNodeStatus.fromJson(
        json['edge_gateway'] as Map<String, dynamic>?,
        fallbackName: 'Edge Gateway API',
        fallbackPort: 8000,
      ),
      aiService: ServiceNodeStatus.fromJson(
        json['ai_service'] as Map<String, dynamic>?,
        fallbackName: 'AI & Central API',
        fallbackPort: 8001,
      ),
      mqttBroker: ServiceNodeStatus.fromJson(
        json['mqtt_broker'] as Map<String, dynamic>?,
        fallbackName: 'Mosquitto MQTT',
        fallbackPort: 1883,
      ),
      database: ServiceNodeStatus.fromJson(
        json['database'] as Map<String, dynamic>?,
        fallbackName: 'PostgreSQL / TimescaleDB',
        fallbackPort: 5432,
      ),
    );
  }
}

class AuditLogEntryModel {
  const AuditLogEntryModel({
    required this.id,
    required this.timestamp,
    required this.type,
    required this.target,
    required this.detail,
    required this.level,
    this.roomId,
  });

  final String id;
  final String timestamp;
  final String type;
  final String target;
  final String detail;
  final String level;
  final String? roomId;

  factory AuditLogEntryModel.fromJson(Map<String, dynamic> json) {
    return AuditLogEntryModel(
      id: (json['id'] ?? '').toString(),
      timestamp: (json['timestamp'] ?? '').toString(),
      type: (json['type'] ?? 'Agent Tool Calls').toString(),
      target: (json['target'] ?? '').toString(),
      detail: (json['detail'] ?? '').toString(),
      level: (json['level'] ?? 'INFO').toString(),
      roomId: json['room_id']?.toString(),
    );
  }
}

class SystemRepository {
  SystemRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Future<SystemHealthModel> getSystemHealth() async {
    final resp = await _dio.get<Map<String, dynamic>>('/api/system/health');
    return SystemHealthModel.fromJson(resp.data ?? const {});
  }

  Future<List<AuditLogEntryModel>> getAuditLogs({int limit = 30}) async {
    final resp = await _dio.get<List<dynamic>>(
      '/api/audit-logs',
      queryParameters: {'limit': limit},
    );
    final raw = resp.data ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(AuditLogEntryModel.fromJson)
        .toList();
  }
}

final systemRepositoryProvider = Provider<SystemRepository>((ref) {
  return SystemRepository(dio: ref.watch(dioProvider));
});

final systemHealthProvider =
    FutureProvider.autoDispose<SystemHealthModel>((ref) {
  return ref.watch(systemRepositoryProvider).getSystemHealth();
});

final auditLogsProvider =
    FutureProvider.autoDispose<List<AuditLogEntryModel>>((ref) {
  return ref.watch(systemRepositoryProvider).getAuditLogs(limit: 30);
});

class SystemProfileScreen extends ConsumerStatefulWidget {
  const SystemProfileScreen({super.key});

  @override
  ConsumerState<SystemProfileScreen> createState() =>
      _SystemProfileScreenState();
}

class _SystemProfileScreenState extends ConsumerState<SystemProfileScreen> {
  String _subTab = 'health';

  void _openChangeServerDialog(String currentUrl) {
    final ctrl = TextEditingController(text: currentUrl);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đổi địa chỉ Central Backend'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pixel Emulator dùng http://10.0.2.2:8001. Máy thật dùng IP LAN.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'API Base URL',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await ref
                    .read(serverConfigProvider.notifier)
                    .updateServerApiUrl(ctrl.text);
                if (ctx.mounted) Navigator.of(ctx).pop();
              } catch (err) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(err.toString())),
                  );
                }
              }
            },
            child: const Text('Áp dụng'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    final endpoints = ref.watch(serverConfigProvider);
    final roomsState = ref.watch(roomsControllerProvider);
    final healthAsync = ref.watch(systemHealthProvider);
    final auditAsync = ref.watch(auditLogsProvider);

    if (user == null) return const SizedBox.shrink();
    final isStaff = user.role != CampusRole.student;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(systemHealthProvider);
        ref.invalidate(auditLogsProvider);
        await ref.read(roomsControllerProvider.notifier).loadAll(silent: true);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFFDBEAFE),
                        child: Text(
                          user.username.substring(0, 1).toUpperCase(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1D4ED8),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.displayName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${user.email} · @${user.username}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Chip(
                        label: Text(
                          user.role.vietnameseLabel,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  Row(
                    children: [
                      const Icon(
                        Icons.dns_outlined,
                        size: 18,
                        color: Color(0xFF475569),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          endpoints.apiBaseUrl,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            _openChangeServerDialog(endpoints.apiBaseUrl),
                        child: const Text('Đổi Server'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (isStaff) ...[
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'health', label: Text('Dịch vụ')),
                ButtonSegment(value: 'devices', label: Text('ESP32')),
                ButtonSegment(value: 'audit', label: Text('Audit Logs')),
              ],
              selected: {_subTab},
              onSelectionChanged: (s) => setState(() => _subTab = s.first),
            ),
            const SizedBox(height: 12),
          ],
          if (_subTab == 'health' || !isStaff)
            healthAsync.when(
              data: (h) => _HealthPanel(health: h),
              loading: () => const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Không lấy được trạng thái dịch vụ: ${extractDioErrorMessage(err)}',
                  ),
                ),
              ),
            )
          else if (_subTab == 'devices')
            _DevicesSection(
              devices: roomsState.devices,
              rooms: roomsState.rooms,
              isAdmin: user.role == CampusRole.admin,
            )
          else
            auditAsync.when(
              data: (logs) => _AuditLogsSection(logs: logs),
              loading: () => const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Lỗi tải Audit Logs: $err'),
                ),
              ),
            ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            key: const Key('profile_logout_button'),
            onPressed: () {
              ref.read(authControllerProvider.notifier).logout();
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFB91C1C),
              minimumSize: const Size.fromHeight(46),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Đăng xuất & Xóa JWT trong Android Keystore'),
          ),
        ],
      ),
    );
  }
}

class _HealthPanel extends StatelessWidget {
  const _HealthPanel({required this.health});

  final SystemHealthModel health;

  @override
  Widget build(BuildContext context) {
    final nodes = [
      health.aiService,
      health.edgeGateway,
      health.mqttBroker,
      health.database,
    ];

    return Card(
      child: Column(
        children: [
          for (var i = 0; i < nodes.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              leading: Icon(
                nodes[i].isHealthy
                    ? Icons.check_circle_rounded
                    : Icons.cancel_rounded,
                color: nodes[i].isHealthy
                    ? const Color(0xFF059669)
                    : const Color(0xFFDC2626),
              ),
              title: Text(
                nodes[i].name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('Cổng dịch vụ: :${nodes[i].port}'),
              trailing: Text(
                nodes[i].status.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: nodes[i].isHealthy
                      ? const Color(0xFF047857)
                      : const Color(0xFFB91C1C),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DevicesSection extends ConsumerWidget {
  const _DevicesSection({
    required this.devices,
    required this.rooms,
    required this.isAdmin,
  });

  final List<DeviceModel> devices;
  final List<RoomModel> rooms;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (devices.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Chưa có node phần cứng ESP32 nào đăng ký.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      children: [
        for (final d in devices) ...[
          Card(
            child: ListTile(
              leading: Icon(
                Icons.developer_board_rounded,
                color: d.isOnline
                    ? const Color(0xFF059669)
                    : const Color(0xFF94A3B8),
              ),
              title: Text(
                d.name ?? d.macAddress,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'MAC: ${d.macAddress} · ${d.roomId != null ? "Đã gán phòng" : "Chưa gán phòng"}',
                style: const TextStyle(fontSize: 12),
              ),
              trailing: (isAdmin && rooms.isNotEmpty)
                  ? TextButton(
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          showDragHandle: true,
                          builder: (ctx) => ListView(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                            children: [
                              Text(
                                'Gán thiết bị ${d.macAddress} vào phòng:',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (final r in rooms)
                                ListTile(
                                  title: Text(r.name),
                                  subtitle: Text(r.locationSubtitle),
                                  onTap: () async {
                                    Navigator.of(ctx).pop();
                                    await ref
                                        .read(roomsRepositoryProvider)
                                        .assignDeviceToRoom(d.id, r.id);
                                    await ref
                                        .read(roomsControllerProvider.notifier)
                                        .loadAll(silent: true);
                                  },
                                ),
                            ],
                          ),
                        );
                      },
                      child: const Text('Gán phòng'),
                    )
                  : Text(d.status.toUpperCase()),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _AuditLogsSection extends StatelessWidget {
  const _AuditLogsSection({required this.logs});

  final List<AuditLogEntryModel> logs;

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Chưa có bản ghi kiểm toán nào.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Card(
      child: Column(
        children: [
          for (var i = 0; i < logs.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              dense: true,
              leading: Icon(
                logs[i].level == 'WARN' || logs[i].level == 'ERROR'
                    ? Icons.warning_amber_rounded
                    : Icons.receipt_long_outlined,
                color: logs[i].level == 'WARN' || logs[i].level == 'ERROR'
                    ? const Color(0xFFB45309)
                    : const Color(0xFF1D4ED8),
                size: 19,
              ),
              title: Text(
                '${logs[i].target} · ${logs[i].type}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                logs[i].detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Text(
                logs[i].timestamp,
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
