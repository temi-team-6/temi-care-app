import 'package:flutter/material.dart';

import '../app.dart';
import '../core/auth_client.dart';
import '../core/auth_controller.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.auth});
  final AuthController auth;
  @override
  Widget build(BuildContext context) {
    final user = auth.user!;
    final guardian = user.role == UserRole.guardian;
    final features = guardian
        ? const [
            (Icons.insights_outlined, '주간 리포트', '한 주의 기록과 일상 변화를 살펴봐요.'),
            (Icons.chat_bubble_outline, '질문과 응답', '수면과 컨디션에 대한 질문에 답해요.'),
            (Icons.notifications_none, '변화 알림', '함께 확인할 변화 소식을 모아봐요.'),
          ]
        : const [
            (Icons.task_alt_outlined, '확인 요청', '현장에서 확인할 요청을 살펴봐요.'),
            (Icons.edit_note_outlined, '현장 메모', '관찰한 일상과 컨디션을 기록해요.'),
            (Icons.notifications_none, '우선순위 알림', '먼저 살펴야 할 소식을 확인해요.'),
          ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: canvas,
        title: const Text(
          'temi care',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.7),
        ),
        actions: [
          TextButton(
            key: const Key('logout'),
            onPressed: auth.busy ? null : auth.logout,
            child: const Text('로그아웃'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0ECE5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${user.roleLabel} 홈',
                      key: const Key('role-home'),
                      style: const TextStyle(
                        color: teal,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '${user.name}님,\n반갑습니다.',
                    style: const TextStyle(
                      fontSize: 30,
                      height: 1.4,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    guardian ? '소중한 분의 일상, 함께 살펴요.' : '오늘의 돌봄을 함께 이어가요.',
                    style: const TextStyle(
                      color: Color(0xFF637975),
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: ink,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.spa_outlined,
                          color: Color(0xFFB8DCCC),
                          size: 32,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          guardian
                              ? '작은 변화에도\n마음을 기울일 수 있도록'
                              : '필요한 순간에\n돌봄이 닿을 수 있도록',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '${user.roleLabel} 계정으로 연결되었습니다.',
                          style: const TextStyle(
                            color: Color(0xFFC7D9D5),
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (auth.error != null) ...[
                    const SizedBox(height: 18),
                    ErrorNotice(auth.error!),
                  ],
                  const SizedBox(height: 30),
                  const Text(
                    '함께할 돌봄 서비스',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  for (final feature in features)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFE4E9E3)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(feature.$1, color: teal, size: 26),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    feature.$2,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    feature.$3,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF637975),
                                      height: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    '준비 중',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF637975),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    '연결 계정 · ${user.username}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF637975),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
