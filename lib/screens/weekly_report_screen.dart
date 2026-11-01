import 'package:flutter/material.dart';

import '../app.dart';
import '../core/care_models.dart';
import '../core/weekly_report.dart';
import 'care_widgets.dart';

class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({
    super.key,
    required this.summary,
    required this.onRefresh,
  });
  final ResidentSummary summary;
  final Future<void> Function() onRefresh;
  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  late DateTime start = weekStart(seoulDate(DateTime.now()));
  late bool synthetic =
      (widget.summary.sessions ?? []).isNotEmpty &&
      !(widget.summary.sessions ?? []).any((r) => !r.synthetic);
  String date(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

  Widget metric(
    String title,
    String unit,
    double? Function(SessionRecord) read,
    WeeklyReport current,
    WeeklyReport previous,
  ) {
    final values = current.values(read);
    final old = previous.values(read);
    final avg = WeeklyReport.average(values);
    final before = WeeklyReport.average(old);
    final comparable = values.length >= 2 && old.length >= 2;
    final delta = comparable ? avg! - before! : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Text(
            avg == null
                ? '측정값 없음'
                : '${avg.toStringAsFixed(2)} $unit · ${values.length}회 평균',
          ),
          const SizedBox(height: 5),
          Text(
            delta == null
                ? '전주 비교 자료 부족 · 양쪽 주에 유효값 2회 이상 필요'
                : '전주 평균 대비 ${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(2)} ${unit == '%' ? '%p' : unit}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF637975)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessions = widget.summary.sessions ?? [];
    final currentWeek = weekStart(seoulDate(DateTime.now()));
    final current = WeeklyReport(sessions, start, synthetic: synthetic);
    final previous = WeeklyReport(
      sessions,
      start.subtract(const Duration(days: 7)),
      synthetic: synthetic,
    );
    final daily = List.generate(
      7,
      (i) => WeeklyReport.average(
        current.values((r) => r.speed, day: start.add(Duration(days: i))),
      ),
    );
    final maxSpeed = daily.whereType<double>().fold<double>(
      1,
      (a, b) => a > b ? a : b,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${widget.summary.resident.name}님의 주간 리포트',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            IconButton(
              key: const Key('report-previous'),
              tooltip: '이전 주',
              onPressed: () => setState(
                () => start = start.subtract(const Duration(days: 7)),
              ),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${date(start)} ~ ${date(start.add(const Duration(days: 6)))}',
                textAlign: TextAlign.center,
              ),
            ),
            IconButton(
              key: const Key('report-next'),
              tooltip: '다음 주',
              onPressed: start.isBefore(currentWeek)
                  ? () => setState(
                      () => start = start.add(const Duration(days: 7)),
                    )
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        TextButton(
          onPressed: () => setState(() => start = currentWeek),
          child: const Text('이번 주로'),
        ),
        const Text('월요일~일요일 · 한국 시간 기준'),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          children: [
            ChoiceChip(
              label: const Text('실제 기록'),
              selected: !synthetic,
              onSelected: (_) => setState(() => synthetic = false),
            ),
            ChoiceChip(
              label: const Text('시연용 가상 기록'),
              selected: synthetic,
              onSelected: (_) => setState(() => synthetic = true),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (synthetic) ...[
          const SurfaceCard(child: Text('시연용 가상 데이터입니다. 실제 기록과 분리해 집계합니다.')),
          const SizedBox(height: 16),
        ],
        if (widget.summary.error != null ||
            widget.summary.sessions == null) ...[
          ErrorNotice(widget.summary.error ?? '검사 기록을 불러오지 못했습니다.'),
          TextButton(
            onPressed: widget.onRefresh,
            child: const Text('기록 다시 불러오기'),
          ),
        ] else if (current.records.isEmpty)
          const EmptyPanel(
            icon: Icons.date_range,
            title: '이 주의 검사 기록이 없습니다',
            message: '이전 주나 다른 기록 종류를 선택해 주세요.',
          )
        else ...[
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '검사 완료 ${current.completed.length}회 · 진행/중단 등 ${current.records.length - current.completed.length}회',
                ),
                const SizedBox(height: 12),
                const Text(
                  '완료된 검사의 유효한 측정값만 집계합니다. 항목별 측정 횟수는 다를 수 있습니다.',
                  style: TextStyle(fontSize: 12, height: 1.6),
                ),
                const SizedBox(height: 20),
                metric('평균 보행 속도', 'm/s', (r) => r.speed, current, previous),
                metric(
                  '말하며 걷기 비용 · 동물 이름',
                  '%',
                  (r) => r.animalsCost,
                  current,
                  previous,
                ),
                metric(
                  '말하며 걷기 비용 · 거꾸로 세기',
                  '%',
                  (r) => r.countdownCost,
                  current,
                  previous,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '요일별 평균 보행 속도 (m/s)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(7, (i) {
                    final value = daily[i];
                    final day = ['월', '화', '수', '목', '금', '토', '일'][i];
                    return Expanded(
                      child: Semantics(
                        label:
                            '$day요일 ${value == null ? '측정값 없음' : '${value.toStringAsFixed(2)} m/s'}',
                        child: Column(
                          children: [
                            FittedBox(
                              child: Text(
                                value?.toStringAsFixed(2) ?? '—',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 100,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  width: 18,
                                  height: value == null
                                      ? 0
                                      : (value / maxSpeed * 100)
                                            .clamp(0, 100)
                                            .toDouble(),
                                  decoration: BoxDecoration(
                                    color: teal,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(day),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                const Text(
                  '— 는 측정값 없음입니다. 0과 구분합니다.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        const Text(
          '기록을 요약한 화면이며 진단이나 건강 상태 판정이 아닙니다. 측정 조건과 횟수가 달라질 수 있습니다.',
          style: TextStyle(fontSize: 12, height: 1.6),
        ),
      ],
    );
  }
}
