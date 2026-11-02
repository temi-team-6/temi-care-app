import 'package:flutter/material.dart';

import '../app.dart';
import '../core/auth_controller.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.auth});
  final AuthController auth;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _obscured = true;
  bool _signingUp = false;
  void _submit() {
    if (widget.auth.busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    widget.auth.login(_username.text, _password.text);
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _signingUp
      ? SignupScreen(onClose: () => setState(() => _signingUp = false))
      : Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 28,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 440,
                      minHeight: (constraints.maxHeight - 56).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: teal,
                                borderRadius: BorderRadius.circular(17),
                              ),
                              child: const Icon(
                                Icons.spa_outlined,
                                color: Colors.white,
                                size: 27,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'temi care',
                              style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.7,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 42),
                        const Text(
                          '가까이에서,\n함께 살피는 일상',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                            letterSpacing: -1.2,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          '보호자와 요양사를 위한 돌봄 연결\n내 계정으로 로그인해 시작하세요.',
                          style: TextStyle(
                            fontSize: 15,
                            color: Color(0xFF637975),
                            height: 1.7,
                          ),
                        ),
                        const SizedBox(height: 34),
                        Form(
                          key: _form,
                          child: AutofillGroup(
                            onDisposeAction: AutofillContextAction.cancel,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '아이디',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 9),
                                TextFormField(
                                  key: const Key('username'),
                                  controller: _username,
                                  enabled: !widget.auth.busy,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  autofillHints: const [AutofillHints.username],
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    hintText: '아이디를 입력하세요',
                                    prefixIcon: Icon(Icons.person_outline),
                                  ),
                                  validator: (value) =>
                                      value == null || value.trim().isEmpty
                                      ? '아이디를 입력해 주세요.'
                                      : null,
                                ),
                                const SizedBox(height: 22),
                                const Text(
                                  '비밀번호',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 9),
                                TextFormField(
                                  key: const Key('password'),
                                  controller: _password,
                                  enabled: !widget.auth.busy,
                                  obscureText: _obscured,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  autofillHints: const [AutofillHints.password],
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: InputDecoration(
                                    hintText: '비밀번호를 입력하세요',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(
                                        () => _obscured = !_obscured,
                                      ),
                                      tooltip: _obscured
                                          ? '비밀번호 보기'
                                          : '비밀번호 숨기기',
                                      icon: Icon(
                                        _obscured
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                  validator: (value) =>
                                      value == null || value.isEmpty
                                      ? '비밀번호를 입력해 주세요.'
                                      : null,
                                ),
                                if (widget.auth.error != null) ...[
                                  const SizedBox(height: 18),
                                  ErrorNotice(widget.auth.error!),
                                ],
                                const SizedBox(height: 26),
                                FilledButton(
                                  key: const Key('login'),
                                  onPressed: widget.auth.busy ? null : _submit,
                                  child: widget.auth.busy
                                      ? const SizedBox(
                                          height: 23,
                                          width: 23,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text('로그인'),
                                            SizedBox(width: 10),
                                            Icon(Icons.arrow_forward, size: 19),
                                          ],
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: TextButton(
                            key: const Key('open-signup'),
                            onPressed: widget.auth.busy
                                ? null
                                : () {
                                    FocusScope.of(context).unfocus();
                                    _password.clear();
                                    setState(() => _signingUp = true);
                                  },
                            child: const Text('처음이신가요? 회원가입'),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 16,
                              color: Color(0xFF637975),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '배정된 계정으로 로그인하면 역할에 맞는 화면으로 연결됩니다.',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.6,
                                  color: Color(0xFF637975),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
}
