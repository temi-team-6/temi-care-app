import 'package:flutter/material.dart';

import '../app.dart';
import '../core/auth_client.dart';
import '../core/care_models.dart';
import '../core/care_repository.dart';
import '../core/weekly_report.dart';
import 'care_widgets.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.resident,
    required this.repository,
    required this.onRecords,
  });
  final Resident resident;
  final CareRepository repository;
  final VoidCallback onRecords;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final form = GlobalKey<FormState>();
  final List<({String question, ChatReply reply})> turns = [];
  bool sending = false;
  bool uncertain = false;
  String? error;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (sending ||
        uncertain ||
        widget.repository.auth.saving ||
        !form.currentState!.validate()) {
      return;
    }
    final question = input.text.trim();
    FocusScope.of(context).unfocus();
    setState(() {
      sending = true;
      error = null;
    });
    try {
      final reply = await widget.repository.chat(widget.resident.id, question);
      if (!mounted) return;
      setState(() {
        turns.add((question: question, reply: reply));
        input.clear();
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          error = e.message;
          uncertain = e.uncertain;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = '전송 결과를 확인하지 못했습니다. 질문이 이미 저장됐을 수 있으니 관찰 기록을 확인해 주세요.';
          uncertain = true;
        });
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '${widget.resident.name}님 질문 챗봇',
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 16),
      const SurfaceCard(
        child: Text(
          '현재는 정해진 안내를 돌려주는 시연용 챗봇입니다. 진단하지 않습니다.\n'
          '질문은 어르신의 관찰 기록에 저장됩니다. 이 화면의 대화는 나가면 지워지며 이전 답변은 다시 불러올 수 없습니다.',
          style: TextStyle(height: 1.6),
        ),
      ),
      const SizedBox(height: 20),
      for (final turn in turns) ...[
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('내 질문', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(turn.question),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CareBadge(turn.reply.mock ? '시연용 고정 응답' : '서버 응답'),
              const SizedBox(height: 12),
              SelectableText(
                turn.reply.text,
                style: const TextStyle(height: 1.7),
              ),
              const SizedBox(height: 10),
              Text(
                displayTime(turn.reply.generatedAt),
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
      Form(
        key: form,
        child: TextFormField(
          key: const Key('chat-input'),
          controller: input,
          readOnly: sending || uncertain || widget.repository.auth.saving,
          minLines: 2,
          maxLines: 5,
          maxLength: 2000,
          decoration: const InputDecoration(
            labelText: '질문',
            hintText: '궁금한 점이나 관찰한 변화를 적어주세요',
          ),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? '질문을 입력해 주세요.' : null,
        ),
      ),
      if (error != null) ...[const SizedBox(height: 12), ErrorNotice(error!)],
      const SizedBox(height: 16),
      if (uncertain)
        OutlinedButton(
          onPressed: widget.onRecords,
          child: const Text('관찰 기록으로 돌아가기'),
        )
      else
        FilledButton.icon(
          key: const Key('chat-send'),
          onPressed: sending || widget.repository.auth.saving ? null : send,
          icon: const Icon(Icons.send_outlined),
          label: Text(sending ? '답변을 기다리는 중…' : '질문 보내기'),
        ),
    ],
  );
}
