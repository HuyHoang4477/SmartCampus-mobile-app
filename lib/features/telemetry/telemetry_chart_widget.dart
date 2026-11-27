import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/dio_client.dart';

class TelemetryPointModel {
  const TelemetryPointModel({
    required this.bucket,
    required this.temperature,
    required this.humidity,
    required this.smoke,
    required this.co2,
    required this.timeLabel,
    this.roomId,
  });

  final String bucket;
  final String? roomId;
  final double temperature;
  final double humidity;
  final double smoke;
  final double co2;
  final String timeLabel;

  double valueOf(String metric) {
    switch (metric) {
      case 'humidity':
        return humidity;
      case 'smoke':
        return smoke;
      case 'co2':
        return co2;
      default:
        return temperature;
    }
  }

  factory TelemetryPointModel.fromJson(Map<String, dynamic> json) {
    double numVal(dynamic v, double fallback) {
      if (v is num) return v.toDouble();
      if (v != null) return double.tryParse(v.toString()) ?? fallback;
      return fallback;
    }

    return TelemetryPointModel(
      bucket: (json['bucket'] ?? '').toString(),
      roomId: json['room_id']?.toString(),
      temperature: numVal(json['temperature'], 26.0),
      humidity: numVal(json['humidity'], 60.0),
      smoke: numVal(json['smoke'], 120.0),
      co2: numVal(json['co2'], 500.0),
      timeLabel: (json['time_label'] ?? '').toString(),
    );
  }
}

class TelemetryRepository {
  TelemetryRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Future<List<TelemetryPointModel>> getHistory({
    String? roomId,
    int limit = 20,
  }) async {
    final resp = await _dio.get<List<dynamic>>(
      '/api/telemetry/history',
      queryParameters: {
        if (roomId != null && roomId.isNotEmpty) 'room_id': roomId,
        'limit': limit,
      },
    );
    final raw = resp.data ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(TelemetryPointModel.fromJson)
        .toList();
  }
}

final telemetryRepositoryProvider = Provider<TelemetryRepository>((ref) {
  return TelemetryRepository(dio: ref.watch(dioProvider));
});

final telemetryHistoryProvider =
    FutureProvider.autoDispose.family<List<TelemetryPointModel>, String>(
  (ref, roomId) {
    return ref
        .watch(telemetryRepositoryProvider)
        .getHistory(roomId: roomId, limit: 20);
  },
);

class TelemetryChartCard extends ConsumerStatefulWidget {
  const TelemetryChartCard({
    required this.roomId,
    super.key,
  });

  final String roomId;

  @override
  ConsumerState<TelemetryChartCard> createState() => _TelemetryChartCardState();
}

class _TelemetryChartCardState extends ConsumerState<TelemetryChartCard> {
  String _metric = 'temperature';

  static const _metrics = [
    ('temperature', 'Nhiệt độ (°C)', Color(0xFF2563EB)),
    ('humidity', 'Độ ẩm (%)', Color(0xFF0891B2)),
    ('co2', 'CO₂ (ppm)', Color(0xFF059669)),
    ('smoke', 'Khói MQ2', Color(0xFFD97706)),
  ];

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(telemetryHistoryProvider(widget.roomId));
    final selectedMeta =
        _metrics.firstWhere((m) => m.$1 == _metric, orElse: () => _metrics[0]);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Biểu đồ Chuỗi thời gian 2D',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Làm mới biểu đồ',
                  onPressed: () {
                    ref.invalidate(telemetryHistoryProvider(widget.roomId));
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (keyName, label, _) in _metrics)
                  ChoiceChip(
                    label: Text(label, style: const TextStyle(fontSize: 11.5)),
                    selected: _metric == keyName,
                    onSelected: (_) => setState(() => _metric = keyName),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            historyAsync.when(
              data: (points) {
                if (points.length < 2) {
                  return const SizedBox(
                    height: 130,
                    child: Center(
                      child: Text(
                        'Chưa đủ điểm đo lịch sử để dựng đường xu hướng.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  );
                }

                final values = points.map((p) => p.valueOf(_metric)).toList();
                final minV = values.reduce(math.min);
                final maxV = values.reduce(math.max);
                final latestV = values.last;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Hiện tại: ${latestV.toStringAsFixed(1)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: selectedMeta.$3,
                          ),
                        ),
                        Text(
                          'Min ${minV.toStringAsFixed(1)} · Max ${maxV.toStringAsFixed(1)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 150,
                      child: CustomPaint(
                        key: const Key('telemetry_2d_painter'),
                        painter: _TelemetryLinePainter(
                          values: values,
                          color: selectedMeta.$3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          points.first.timeLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        Text(
                          points[points.length ~/ 2].timeLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        Text(
                          points.last.timeLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
              loading: () => const SizedBox(
                height: 140,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const SizedBox(
                height: 100,
                child: Center(
                  child: Text(
                    'Không tải được chuỗi telemetry từ Backend.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TelemetryLinePainter extends CustomPainter {
  _TelemetryLinePainter({
    required this.values,
    required this.color,
  });

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;

    final gridPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1;

    for (var i = 0; i <= 3; i++) {
      final y = (size.height - 12) * (i / 3) + 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final span = (maxVal - minVal).abs() < 0.001 ? 1.0 : (maxVal - minVal);
    final stepX = size.width / (values.length - 1);

    final linePath = Path();
    final fillPath = Path();

    for (var i = 0; i < values.length; i++) {
      final x = i * stepX;
      final norm = (values[i] - minVal) / span;
      final y = (size.height - 16) - norm * (size.height - 28) + 6;
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          color.withValues(alpha: 0.24),
          color.withValues(alpha: 0.02),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Offset.zero & size);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(linePath, strokePaint);

    // Highlight latest point
    final lastNorm = (values.last - minVal) / span;
    final lastY = (size.height - 16) - lastNorm * (size.height - 28) + 6;
    canvas.drawCircle(
      Offset(size.width, lastY),
      4.2,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _TelemetryLinePainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.color != color;
  }
}
