import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'care_widgets.dart';

/// Input preview only until the server supports resident creation and linking.
/// Deliberately has no repository, local persistence, or success callback.
class ResidentRegistration extends StatefulWidget {
  const ResidentRegistration({super.key, required this.staffName});
  final String staffName;

  @override
  State<ResidentRegistration> createState() => _ResidentRegistrationState();
}

class _ResidentRegistrationState extends State<ResidentRegistration> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final year = TextEditingController();
  final guardian = TextEditingController();
  bool reviewed = false;

  @override
  void dispose() {
    name.dispose();
    year.dispose();
    guardian.dispose();
    super.dispose();
  }

  void review() {
    FocusScope.of(context).unfocus();
    if (form.currentState!.validate()) setState(() => reviewed = true);
  }

  @override
  Widget build(BuildContext context) => Form(
    key: form,
    onChanged: () {
      if (reviewed) setState(() => reviewed = false);
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '어르신 추가',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        const SurfaceCard(
          child: Text(
            '등록 기능을 준비하고 있습니다. 지금은 입력 내용만 확인할 수 있으며, '
            '서버에 저장되거나 담당 목록에 추가되지 않습니다.\n'
            '이 화면을 나가면 입력 내용은 지워집니다.',
            style: TextStyle(height: 1.6),
          ),
        ),
        const SizedBox(height: 24),
        TextFormField(
          key: const Key('resident-name-input'),
          controller: name,
          maxLength: 100,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: '어르신 이름 *'),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? '어르신 이름을 입력해 주세요.' : null,
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const Key('resident-year-input'),
          controller: year,
          maxLength: 4,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: '출생연도 (선택)',
            hintText: '예: 1948',
          ),
          validator: (value) {
            final input = (value ?? '').trim();
            if (input.isEmpty) return null;
            final parsed = int.tryParse(input);
            if (input.length != 4 ||
                parsed == null ||
                parsed < 1900 ||
                parsed > DateTime.now().year) {
              return '1900년부터 올해까지 네 자리로 입력해 주세요.';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        const Text(
          '보호자 연결은 선택 사항입니다.',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text('보호자가 없는 분도 등록할 수 있도록 준비 중입니다.'),
        const SizedBox(height: 14),
        TextFormField(
          key: const Key('resident-guardian-input'),
          controller: guardian,
          maxLength: 100,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => review(),
          decoration: const InputDecoration(
            labelText: '보호자 아이디 (선택)',
            helperText: '계정 존재 여부와 연결 권한은 아직 확인되지 않습니다.',
            helperMaxLines: 2,
          ),
        ),
        const SizedBox(height: 16),
        Text('담당 요양사로 연결 예정: ${widget.staffName}'),
        const SizedBox(height: 24),
        FilledButton.icon(
          key: const Key('resident-review'),
          onPressed: review,
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('입력 내용 확인'),
        ),
        if (reviewed) ...[
          const SizedBox(height: 20),
          SurfaceCard(
            key: const Key('resident-registration-preview'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '입력 내용 · 저장되지 않음',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                Text('이름: ${name.text.trim()}'),
                const SizedBox(height: 8),
                Text('출생연도: ${year.text.isEmpty ? '미입력' : '${year.text}년'}'),
                const SizedBox(height: 8),
                Text(
                  '보호자: ${guardian.text.trim().isEmpty ? '연결 안 함' : '${guardian.text.trim()} (확인 전)'}',
                ),
                const SizedBox(height: 14),
                const Text('등록 기능이 연결되면 저장할 수 있습니다.'),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}
