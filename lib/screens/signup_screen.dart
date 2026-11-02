import 'package:flutter/material.dart';

import '../app.dart';
import '../core/auth_client.dart';
import 'care_widgets.dart';

enum _SignupStep { role, invitation, details, review }

/// Screen prototype only. This widget has no API or persistence dependency.
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key, required this.onClose});
  final VoidCallback onClose;
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  _SignupStep step = _SignupStep.role;
  UserRole? role;
  final detailsForm = GlobalKey<FormState>();
  final codeForm = GlobalKey<FormState>();
  final name = TextEditingController();
  final username = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  final invitation = TextEditingController();
  bool obscure = true;
  bool get staff => role == UserRole.staff;

  void clearPasswords() {
    password.clear();
    confirmation.clear();
    obscure = true;
  }

  void choose(UserRole selected) {
    FocusScope.of(context).unfocus();
    setState(() {
      name.clear();
      username.clear();
      invitation.clear();
      clearPasswords();
      role = selected;
      step = staff ? _SignupStep.invitation : _SignupStep.details;
    });
  }

  void back() {
    FocusScope.of(context).unfocus();
    if (step == _SignupStep.role) {
      widget.onClose();
      return;
    }
    setState(() {
      clearPasswords();
      step = switch (step) {
        _SignupStep.review => _SignupStep.details,
        _SignupStep.details when staff => _SignupStep.invitation,
        _ => _SignupStep.role,
      };
    });
  }

  void review() {
    if (!detailsForm.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      clearPasswords();
      step = _SignupStep.review;
    });
  }

  @override
  void dispose() {
    for (final controller in [
      name,
      username,
      password,
      confirmation,
      invitation,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget roleCard(
    UserRole value,
    IconData icon,
    String title,
    String description,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('signup-role-${value.name}'),
        onTap: () => choose(value),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Row(
            children: [
              Icon(icon, size: 32, color: teal),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(description, style: const TextStyle(height: 1.6)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    ),
  );

  Widget invitationStep() => Form(
    key: codeForm,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '기관 초대코드를 입력하세요',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        const Text(
          '기관에서 받은 코드로 가입을 준비합니다. 코드가 없으면 기관 담당자에게 초대를 요청해 주세요.',
          style: TextStyle(height: 1.7),
        ),
        const SizedBox(height: 24),
        TextFormField(
          key: const Key('signup-invitation'),
          controller: invitation,
          maxLength: 64,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: '기관 초대코드',
            helperText: '현재는 코드의 유효성·기관 정보를 확인하지 않습니다.',
            helperMaxLines: 2,
          ),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? '기관 초대코드를 입력해 주세요.' : null,
        ),
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('signup-code-next'),
          onPressed: () {
            if (!codeForm.currentState!.validate()) return;
            FocusScope.of(context).unfocus();
            setState(() => step = _SignupStep.details);
          },
          child: const Text('다음'),
        ),
      ],
    ),
  );

  Widget detailsStep() => Form(
    key: detailsForm,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${staff ? '요양사' : '보호자'} 가입 정보',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Text(
          staff
              ? '기관 확인·승인 후 허용된 어르신을 조회하는 흐름으로 준비합니다.'
              : '가입과 어르신 연결은 별도입니다. 연결 확인 후 해당 어르신의 기록을 조회하는 흐름으로 준비합니다.',
          style: const TextStyle(height: 1.7),
        ),
        if (staff) ...[
          const SizedBox(height: 12),
          const CareBadge('초대코드 입력됨 · 기관 확인 전'),
        ],
        const SizedBox(height: 24),
        TextFormField(
          key: const Key('signup-name'),
          controller: name,
          maxLength: 50,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: '이름'),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? '이름을 입력해 주세요.' : null,
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const Key('signup-username'),
          controller: username,
          maxLength: 30,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: '아이디',
            helperText: '영문·숫자·밑줄(_) 4~30자 · 중복 확인 전',
            helperMaxLines: 2,
          ),
          validator: (value) =>
              RegExp(r'^[a-zA-Z0-9_]{4,30}$').hasMatch((value ?? '').trim())
              ? null
              : '영문·숫자·밑줄로 4~30자를 입력해 주세요.',
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const Key('signup-password'),
          controller: password,
          obscureText: obscure,
          maxLength: 64,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: '비밀번호',
            helperText: '8~64자 · 확인 화면으로 이동하면 입력값을 지웁니다.',
            helperMaxLines: 2,
            suffixIcon: IconButton(
              tooltip: obscure ? '비밀번호 보기' : '비밀번호 숨기기',
              onPressed: () => setState(() => obscure = !obscure),
              icon: Icon(
                obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          validator: (value) =>
              (value ?? '').length < 8 ? '비밀번호를 8자 이상 입력해 주세요.' : null,
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const Key('signup-confirmation'),
          controller: confirmation,
          obscureText: obscure,
          maxLength: 64,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => review(),
          decoration: const InputDecoration(labelText: '비밀번호 확인'),
          validator: (value) => value != password.text || (value ?? '').isEmpty
              ? '비밀번호가 일치하지 않습니다.'
              : null,
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('signup-review'),
          onPressed: review,
          child: const Text('입력 내용 확인'),
        ),
      ],
    ),
  );

  Widget reviewStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        '입력 내용 확인',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 20),
      SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('가입 유형: ${staff ? '요양사' : '보호자'}'),
            const SizedBox(height: 12),
            Text('이름: ${name.text.trim()}'),
            const SizedBox(height: 12),
            Text('아이디: ${username.text.trim()}'),
            if (staff) ...[
              const SizedBox(height: 12),
              Text('기관 초대코드: ${invitation.text.trim()} (확인 전)'),
            ],
            const SizedBox(height: 16),
            const Text(
              '비밀번호 입력값은 지웠으며 이 화면에 표시하거나 저장하지 않습니다.',
              style: TextStyle(fontSize: 12, height: 1.6),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      const Text(
        '실제 가입되지 않았습니다.',
        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 10),
      const Text(
        '현재는 화면 확인 단계입니다. 계정 생성·아이디 중복 확인·초대코드 검증·승인 요청은 처리되지 않습니다.',
        style: TextStyle(height: 1.7),
      ),
      const SizedBox(height: 16),
      Text(
        staff
            ? '향후 연결할 흐름: 기관 확인·승인 대기 → 승인 후 허용된 어르신 조회'
            : '향후 연결할 흐름: 계정 생성 → 어르신 연결 대기 → 연결 확인 후 기록 조회',
        style: const TextStyle(height: 1.7),
      ),
      const SizedBox(height: 24),
      OutlinedButton(
        key: const Key('signup-edit'),
        onPressed: back,
        child: const Text('입력 내용 수정'),
      ),
      const SizedBox(height: 12),
      FilledButton(
        key: const Key('signup-return-login'),
        onPressed: widget.onClose,
        child: const Text('로그인으로 돌아가기'),
      ),
      const SizedBox(height: 12),
      const Text(
        '현재 로그인은 팀에서 발급한 기존 계정으로만 가능합니다.',
        style: TextStyle(fontSize: 12),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) back();
    },
    child: Scaffold(
      appBar: AppBar(
        title: const Text('회원가입'),
        leading: IconButton(
          key: const Key('signup-back'),
          tooltip: '이전 화면',
          onPressed: back,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          key: ValueKey(step),
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CareBadge('가입 화면 미리보기'),
                  const SizedBox(height: 12),
                  const Text(
                    '아직 서버에 연결되지 않아 실제 가입·기관 확인·승인이 진행되지 않습니다. 화면을 나가면 입력 내용은 지워집니다.',
                    style: TextStyle(fontSize: 13, height: 1.6),
                  ),
                  const SizedBox(height: 24),
                  if (step == _SignupStep.role) ...[
                    const Text(
                      '어떤 역할로 함께하시나요?',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 24),
                    roleCard(
                      UserRole.guardian,
                      Icons.favorite_outline,
                      '보호자',
                      '연결된 어르신의 검사와 일상을 자세히 살펴요.',
                    ),
                    roleCard(
                      UserRole.staff,
                      Icons.badge_outlined,
                      '요양사',
                      '기관의 확인을 거쳐 여러 어르신의 돌봄을 관리해요.',
                    ),
                  ] else if (step == _SignupStep.invitation)
                    invitationStep()
                  else if (step == _SignupStep.details)
                    detailsStep()
                  else
                    reviewStep(),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
