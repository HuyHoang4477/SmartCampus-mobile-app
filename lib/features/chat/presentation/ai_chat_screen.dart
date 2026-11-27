import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../rooms/providers/rooms_provider.dart';
import '../models/chat_models.dart';
import '../providers/chat_provider.dart';

class AiChatScreen extends ConsumerStatefulWidget {
  const AiChatScreen({super.key});

  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  static const _quickPrompts = [
    'Phòng nào đang có cảnh báo khói?',
    'Quy trình SOP xử lý sự cố khói?',
    'Tóm tắt nhiệt độ và số người các phòng',
  ];

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = preset ?? _inputCtrl.text;
    if (text.trim().isEmpty) return;
    if (preset == null) {
      _inputCtrl.clear();
    }
    await ref.read(chatControllerProvider.notifier).askQuestion(text);
    if (_scrollCtrl.hasClients) {
      await _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatControllerProvider);
    final rooms = ref.watch(roomsControllerProvider).rooms;
    final role = ref.watch(authControllerProvider).user?.role ?? CampusRole.student;

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: chatState.selectedRoomId ?? '',
                isDense: true,
                decoration: const InputDecoration(
                  labelText: 'Ngữ cảnh phòng học',
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Toàn khuôn viên trường'),
                  ),
                  for (final r in rooms)
                    DropdownMenuItem(
                      value: r.id,
                      child: Text('${r.name} (${r.mode})'),
                    ),
                ],
                onChanged: (val) {
                  ref
                      .read(chatControllerProvider.notifier)
                      .selectRoomContext(val);
                },
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _quickPrompts.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    return ActionChip(
                      label: Text(
                        _quickPrompts[idx],
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      onPressed: chatState.isSending
                          ? null
                          : () => _send(_quickPrompts[idx]),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        if (chatState.errorMessage != null)
          Container(
            width: double.infinity,
            color: const Color(0xFFFEF2F2),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              chatState.errorMessage!,
              style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
            ),
          ),
        Expanded(
          child: ListView.builder(
            controller: _scrollCtrl,
            padding: const EdgeInsets.all(14),
            itemCount: chatState.messages.length,
            itemBuilder: (context, idx) {
              final m = chatState.messages[idx];
              return _ChatBubble(
                item: m,
                canExecuteTool: role.canApproveHitl,
                onExecuteTool: () async {
                  final err = await ref
                      .read(chatControllerProvider.notifier)
                      .executeSuggestedAction(m);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        err ??
                            'Đã gửi lệnh thực thi ${m.suggestedAction} thành công!',
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        if (chatState.isSending)
          const LinearProgressIndicator(minHeight: 2),
        SafeArea(
          top: false,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('ai_chat_input'),
                    controller: _inputCtrl,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      hintText: 'Nhập câu hỏi vận hành hoặc SOP...',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  key: const Key('ai_chat_send_button'),
                  onPressed: chatState.isSending ? null : () => _send(),
                  icon: const Icon(Icons.send_rounded, size: 20),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.item,
    required this.canExecuteTool,
    required this.onExecuteTool,
  });

  final ChatMessageItem item;
  final bool canExecuteTool;
  final VoidCallback onExecuteTool;

  @override
  Widget build(BuildContext context) {
    final align =
        item.isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final bg = item.isUser ? const Color(0xFF1D4ED8) : Colors.white;
    final fg = item.isUser ? Colors.white : const Color(0xFF0F172A);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: align,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: item.isUser
                    ? null
                    : Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.text,
                    style: TextStyle(fontSize: 13.5, color: fg, height: 1.4),
                  ),
                  if (item.evidence.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Trích dẫn tài liệu SOP (pgvector RAG):',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final ev in item.evidence)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '• $ev',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                  ],
                  if (item.suggestedAction != null && canExecuteTool) ...[
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      key: Key('chat_exec_${item.id}'),
                      onPressed: item.actionExecuted ? null : onExecuteTool,
                      icon: Icon(
                        item.actionExecuted
                            ? Icons.check_rounded
                            : Icons.bolt_rounded,
                        size: 17,
                      ),
                      label: Text(
                        item.actionExecuted
                            ? 'Đã thực thi ${item.suggestedAction}'
                            : 'Thực thi đề xuất: ${item.suggestedAction}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
