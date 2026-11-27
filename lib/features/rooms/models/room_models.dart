class RoomModel {
  const RoomModel({
    required this.id,
    required this.name,
    required this.mode,
    required this.occupancy,
    required this.doorLocked,
    required this.fanOn,
    this.building,
    this.floor,
    this.capacity,
    this.previousMode,
    this.temperature,
    this.humidity,
    this.co2,
    this.smokeLabel,
  });

  final String id;
  final String name;
  final String? building;
  final int? floor;
  final int? capacity;
  final String mode;
  final String? previousMode;
  final double? temperature;
  final double? humidity;
  final double? co2;
  final int occupancy;
  final bool doorLocked;
  final bool fanOn;
  final String? smokeLabel;

  bool get isWarning =>
      mode.toUpperCase() == 'EMERGENCY' || mode.toUpperCase() == 'SUSPECTED';

  String get locationSubtitle {
    final parts = <String>[];
    if (building != null && building!.isNotEmpty) {
      parts.add('Tòa $building');
    }
    if (floor != null) {
      parts.add('Tầng $floor');
    }
    if (capacity != null) {
      parts.add('Sức chứa $capacity');
    }
    return parts.isEmpty ? 'Phòng học thông minh' : parts.join(' · ');
  }

  String get displaySmoke {
    if (smokeLabel != null && smokeLabel!.isNotEmpty) {
      return smokeLabel!;
    }
    if (mode == 'EMERGENCY') return 'Báo động khói';
    if (mode == 'SUSPECTED') return 'Nghi ngờ khói';
    return 'Bình thường';
  }

  factory RoomModel.fromJson(Map<String, dynamic> json) {
    return RoomModel(
      id: (json['id'] ?? json['room_id'] ?? '').toString(),
      name: (json['name'] ?? 'Phòng học').toString(),
      building: json['building']?.toString(),
      floor: _toIntOrNull(json['floor']),
      capacity: _toIntOrNull(json['capacity']),
      mode: (json['mode'] ?? 'SAVING').toString().toUpperCase(),
      previousMode: json['previous_mode']?.toString(),
      temperature: _toDoubleOrNull(json['temperature']),
      humidity: _toDoubleOrNull(json['humidity']),
      co2: _toDoubleOrNull(json['co2']),
      occupancy: _toIntOrNull(json['occupancy']) ?? 0,
      doorLocked: json['door_locked'] == true,
      fanOn: json['fan_on'] == true,
      smokeLabel: json['smoke']?.toString(),
    );
  }

  RoomModel copyWith({
    String? mode,
    String? previousMode,
    double? temperature,
    double? humidity,
    double? co2,
    int? occupancy,
    bool? doorLocked,
    bool? fanOn,
    String? smokeLabel,
  }) {
    return RoomModel(
      id: id,
      name: name,
      building: building,
      floor: floor,
      capacity: capacity,
      mode: mode ?? this.mode,
      previousMode: previousMode ?? this.previousMode,
      temperature: temperature ?? this.temperature,
      humidity: humidity ?? this.humidity,
      co2: co2 ?? this.co2,
      occupancy: occupancy ?? this.occupancy,
      doorLocked: doorLocked ?? this.doorLocked,
      fanOn: fanOn ?? this.fanOn,
      smokeLabel: smokeLabel ?? this.smokeLabel,
    );
  }

  bool matchesRoomId(String? targetRoomId) {
    if (targetRoomId == null || targetRoomId.isEmpty) return false;
    if (id == targetRoomId) return true;
    final cleanSelf = id.replaceAll('-', '').toLowerCase();
    final cleanTarget = targetRoomId.replaceAll('-', '').toLowerCase();
    return cleanSelf == cleanTarget ||
        cleanSelf.startsWith(cleanTarget) ||
        cleanTarget.startsWith(cleanSelf);
  }

  /// Applies a realtime WebSocket event frame (`room_mode_changed`, `room_telemetry`,
  /// `telemetry_environment`, `telemetry_occupancy`, `fsm_transition`, `room_command`).
  RoomModel applyRealtimePatch(Map<String, dynamic> wsMsg) {
    final inner = wsMsg['data'] is Map<String, dynamic>
        ? wsMsg['data'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final rawMode = wsMsg['mode'] ??
        wsMsg['room_mode'] ??
        wsMsg['current_mode'] ??
        inner['room_mode'] ??
        inner['mode'] ??
        inner['current_mode'] ??
        inner['state'] ??
        (inner['command_type'] == 'mode' ? inner['command_value'] : null);

    final nextMode = rawMode != null
        ? rawMode.toString().trim().toUpperCase().replaceAll('-', '_')
        : mode;

    final nextTemp = _toDoubleOrNull(inner['temperature'] ?? wsMsg['temperature']) ??
        temperature;
    final nextHum =
        _toDoubleOrNull(inner['humidity'] ?? wsMsg['humidity']) ?? humidity;
    final nextCo2 = _toDoubleOrNull(inner['co2'] ?? wsMsg['co2']) ?? co2;

    int nextOcc = occupancy;
    final explicitOcc = _toIntOrNull(
      inner['occupancy'] ??
          inner['occupancy_count'] ??
          inner['count'] ??
          wsMsg['occupancy'],
    );
    if (explicitOcc != null) {
      nextOcc = explicitOcc;
    } else if (inner['occupancy_type'] == 'IN') {
      nextOcc = occupancy + 1;
    } else if (inner['occupancy_type'] == 'OUT') {
      nextOcc = occupancy > 0 ? occupancy - 1 : 0;
    }

    bool nextFan = fanOn;
    if (wsMsg['fan_on'] is bool) {
      nextFan = wsMsg['fan_on'] as bool;
    } else if (inner['fan_on'] is bool) {
      nextFan = inner['fan_on'] as bool;
    } else if (inner['command_type'] == 'fan') {
      final v = (inner['command_value'] ?? '').toString().toLowerCase();
      nextFan = v == 'on' || v == '1' || v == 'true' || v == 'high';
    }

    bool nextDoor = doorLocked;
    if (wsMsg['door_locked'] is bool) {
      nextDoor = wsMsg['door_locked'] as bool;
    } else if (inner['door_locked'] is bool) {
      nextDoor = inner['door_locked'] as bool;
    } else if (inner['command_type'] == 'door') {
      nextDoor =
          (inner['command_value'] ?? '').toString().toLowerCase() == 'locked';
    }

    String? nextSmoke = smokeLabel;
    final rawSmoke =
        inner['smoke'] ?? inner['smoke_value'] ?? inner['smoke_state'];
    if (rawSmoke != null) {
      final numSmoke = _toDoubleOrNull(rawSmoke);
      nextSmoke = numSmoke != null
          ? '${numSmoke.toStringAsFixed(0)} ppm'
          : rawSmoke.toString();
    }

    return copyWith(
      mode: nextMode,
      previousMode: wsMsg['previous_mode']?.toString() ?? previousMode,
      temperature: nextTemp,
      humidity: nextHum,
      co2: nextCo2,
      occupancy: nextOcc,
      fanOn: nextFan,
      doorLocked: nextDoor,
      smokeLabel: nextSmoke,
    );
  }
}

class MetricStatSummary {
  const MetricStatSummary({
    required this.min,
    required this.max,
    required this.avg,
    required this.latest,
  });

  final double min;
  final double max;
  final double avg;
  final double latest;

  factory MetricStatSummary.fromJson(
    Map<String, dynamic>? json, {
    double fallback = 0,
  }) {
    if (json == null) {
      return MetricStatSummary(
        min: fallback,
        max: fallback,
        avg: fallback,
        latest: fallback,
      );
    }
    return MetricStatSummary(
      min: _toDoubleOrNull(json['min']) ?? fallback,
      max: _toDoubleOrNull(json['max']) ?? fallback,
      avg: _toDoubleOrNull(json['avg']) ?? fallback,
      latest: _toDoubleOrNull(json['latest']) ?? fallback,
    );
  }
}

class FsmTimelineItem {
  const FsmTimelineItem({
    required this.time,
    required this.text,
  });

  final String time;
  final String text;

  factory FsmTimelineItem.fromJson(Map<String, dynamic> json) {
    return FsmTimelineItem(
      time: (json['time'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
    );
  }
}

class RoomTelemetryStats {
  const RoomTelemetryStats({
    required this.roomId,
    required this.temperature,
    required this.humidity,
    required this.smoke,
    required this.co2,
    required this.totalIn,
    required this.totalOut,
    required this.currentOccupancy,
    required this.fsmHistory,
  });

  final String roomId;
  final MetricStatSummary temperature;
  final MetricStatSummary humidity;
  final MetricStatSummary smoke;
  final MetricStatSummary co2;
  final int totalIn;
  final int totalOut;
  final int currentOccupancy;
  final List<FsmTimelineItem> fsmHistory;

  factory RoomTelemetryStats.fromJson(Map<String, dynamic> json) {
    final occMap = json['occupancy'] is Map<String, dynamic>
        ? json['occupancy'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawHistory = json['fsm_history'];
    final historyList = <FsmTimelineItem>[];
    if (rawHistory is List) {
      for (final item in rawHistory) {
        if (item is Map<String, dynamic>) {
          historyList.add(FsmTimelineItem.fromJson(item));
        }
      }
    }

    return RoomTelemetryStats(
      roomId: (json['room_id'] ?? '').toString(),
      temperature: MetricStatSummary.fromJson(
        json['temperature'] as Map<String, dynamic>?,
        fallback: 26.5,
      ),
      humidity: MetricStatSummary.fromJson(
        json['humidity'] as Map<String, dynamic>?,
        fallback: 60.0,
      ),
      smoke: MetricStatSummary.fromJson(
        json['smoke'] as Map<String, dynamic>?,
        fallback: 120.0,
      ),
      co2: MetricStatSummary.fromJson(
        json['co2'] as Map<String, dynamic>?,
        fallback: 500.0,
      ),
      totalIn: _toIntOrNull(occMap['total_in']) ?? 0,
      totalOut: _toIntOrNull(occMap['total_out']) ?? 0,
      currentOccupancy: _toIntOrNull(occMap['current']) ?? 0,
      fsmHistory: historyList,
    );
  }
}

class RecentEventModel {
  const RecentEventModel({
    required this.id,
    required this.eventId,
    required this.title,
    required this.description,
    required this.time,
    required this.tone,
    required this.type,
    this.recId,
  });

  final String id;
  final String eventId;
  final String title;
  final String description;
  final String time;
  final String tone;
  final String type;
  final String? recId;

  factory RecentEventModel.fromJson(Map<String, dynamic> json) {
    return RecentEventModel(
      id: (json['id'] ?? '').toString(),
      eventId: (json['event_id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      time: (json['time'] ?? '').toString(),
      tone: (json['tone'] ?? 'blue').toString(),
      type: (json['type'] ?? 'room_state').toString(),
      recId: json['rec_id']?.toString(),
    );
  }
}

class DeviceModel {
  const DeviceModel({
    required this.id,
    required this.macAddress,
    required this.status,
    this.name,
    this.deviceType,
    this.firmwareVersion,
    this.roomId,
    this.lastHeartbeat,
  });

  final String id;
  final String macAddress;
  final String? name;
  final String? deviceType;
  final String? firmwareVersion;
  final String? roomId;
  final String status;
  final String? lastHeartbeat;

  bool get isOnline => status.toLowerCase() == 'online';

  factory DeviceModel.fromJson(Map<String, dynamic> json) {
    return DeviceModel(
      id: (json['id'] ?? '').toString(),
      macAddress: (json['mac_address'] ?? '').toString(),
      name: json['name']?.toString(),
      deviceType: json['device_type']?.toString(),
      firmwareVersion: json['firmware_version']?.toString(),
      roomId: json['room_id']?.toString(),
      status: (json['status'] ?? 'offline').toString(),
      lastHeartbeat: json['last_heartbeat']?.toString(),
    );
  }
}

double? _toDoubleOrNull(dynamic val) {
  if (val == null) return null;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString());
}

int? _toIntOrNull(dynamic val) {
  if (val == null) return null;
  if (val is int) return val;
  if (val is num) return val.round();
  return int.tryParse(val.toString());
}
