import 'package:flutter/material.dart';

import '../app.dart';
import '../core/care_models.dart';
import '../core/care_repository.dart';
import 'care_widgets.dart';

const _muted = Color(0xFF637975);
const _red = Color(0xFF963D26);

/// One test: each walk with its speed, and for the talking walks what the
/// server transcribed and counted. The app only shows what the server sent.
class SessionDetailScreen extends StatefulWidget {
  const SessionDetailScreen({
    super.key,
    required this.repository,
    required this.residentId,
    required this.name,
    required this.session,
  });
  final CareRepository repository;
  final int residentId;
  final String name;
  final SessionRecord session;

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  SessionDetail? detail;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => error = null);
    try {
      final next = await widget.repository.session(
        widget.residentId,
        widget.session.id,
      );
      if (mounted) setState(() => detail = next);
    } catch (e) {
      if (mounted) setState(() => error = errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final trials = detail?.ordered;
    return Scaffold(
      appBar: AppBar(title: Text('${widget.name}님 검사 내용')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              displayTime(s.startedAt),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                CareBadge(s.statusLabel),
                if (s.synthetic) const CareBadge('시연용 가상 기록'),
              ],
            ),
            const SizedBox(height: 16),
            if (error != null) ...[
              Text(error!, style: const TextStyle(color: _red, height: 1.6)),
              TextButton(
                key: const Key('session-retry'),
                onPressed: _load,
                child: const Text('다시 불러오기'),
              ),
            ] else if (trials == null)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (trials.isEmpty)
              const Text(
                '이 검사에는 걷기 기록이 없습니다.',
                style: TextStyle(color: _muted),
              )
            else
              for (final t in trials) ...[
                _TrialCard(trial: t),
                const SizedBox(height: 12),
              ],
            const SizedBox(height: 4),
            const Text(
              '말한 내용은 녹음을 자동으로 받아 적은 것이라 일부 틀릴 수 있습니다. '
              '건강 상태를 판단하지 않습니다.',
              style: TextStyle(fontSize: 11, color: _muted, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrialCard extends StatelessWidget {
  const _TrialCard({required this.trial});
  final TrialRecord trial;

  @override
  Widget build(BuildContext context) {
    final t = trial;
    final talking = t.condition != 'single';
    return SurfaceCard(
      key: ValueKey('trial-${t.id}'),
      padding: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t.attempt > 1
                      ? '${t.conditionLabel} (${t.attempt}번째)'
                      : t.conditionLabel,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              if (!t.valid) CareBadge('다시 걸음 · ${t.reasonLabel}'),
            ],
          ),
          const SizedBox(height: 8),
          Text('보행 속도  ${t.speedLabel}'),
          if (talking) ...[
            const SizedBox(height: 8),
            Text(_countLabel(t), key: ValueKey('trial-count-${t.id}')),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F6F5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: t.transcript == null || t.transcript!.trim().isEmpty
                  ? Text(
                      t.transcript == null ? '받아 적은 말이 없습니다.' : '말소리가 들리지 않았습니다.',
                      key: ValueKey('trial-transcript-${t.id}'),
                      style: const TextStyle(color: _muted),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '실제로 한 말',
                          style: TextStyle(
                            fontSize: 12,
                            color: teal,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          t.transcript!,
                          key: ValueKey('trial-transcript-${t.id}'),
                          style: const TextStyle(height: 1.6),
                        ),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }

  String _countLabel(TrialRecord t) {
    if (t.wordCount == null) return '말한 개수 측정값 없음';
    if (t.condition == 'animals') return '말한 동물 ${t.wordCount}가지';
    final errors = t.errorCount == null ? '' : ' · 틀린 셈 ${t.errorCount}번';
    return '말한 숫자 ${t.wordCount}개$errors';
  }
}
