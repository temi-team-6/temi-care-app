import 'package:flutter/material.dart';

import '../app.dart';
import '../core/auth_client.dart';
import '../core/care_models.dart';
import '../core/care_repository.dart';

class RequestAnswerCard extends StatefulWidget {
  const RequestAnswerCard({
    super.key,
    required this.request,
    required this.repository,
    required this.onChanged,
  });
  final CareRequest request;
  final CareRepository repository;
  final Future<void> Function() onChanged;
  @override
  State<RequestAnswerCard> createState() => _RequestAnswerCardState();
}

class _RequestAnswerCardState extends State<RequestAnswerCard> {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  String? _option;
  String? _error;
  bool _sending = false;
  bool _checking = false;
  bool _uncertain = false;
  bool _closed = false;
  CareRequest? _saved;
  bool get _busy => _sending || _checking || widget.repository.auth.saving;
  bool get _guardian => widget.request.role == 'guardian';
  void _trackDraft() => widget.repository.auth.holdUpdates(
    this,
    _saved == null &&
        (_text.text.isNotEmpty || _option != null || _uncertain || _closed),
  );
  @override
  void initState() {
    super.initState();
    _text.addListener(_trackDraft);
  }

  @override
  void dispose() {
    widget.repository.auth.holdUpdates(this, false);
    _text.dispose();
    super.dispose();
  }

  Future<void> _changed(String message) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    try {
      await widget.onChanged();
    } catch (_) {
      if (mounted) setState(() => _error = '저장은 완료되었습니다. 목록을 새로고침해 주세요.');
    }
  }

  Future<void> _submit() async {
    if (_busy || _saved != null || _closed || _uncertain) return;
    if (widget.request.options.isNotEmpty && _option == null) {
      setState(() => _error = '답변을 하나 선택해 주세요.');
      return;
    }
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    CareRequest? saved;
    try {
      saved = await widget.repository.answerRequest(
        widget.request,
        _option ?? _text.text,
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _uncertain = e.uncertain;
          _closed = e.statusCode == 409 || e.statusCode == 404;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = '저장 결과를 확인하지 못했습니다. 요청 상태를 먼저 확인해 주세요.';
          _uncertain = true;
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (saved != null && mounted) {
      setState(() => _saved = saved);
      await _changed(_guardian ? '답변이 저장되었습니다.' : '확인 결과가 저장되었습니다.');
    }
  }

  Future<void> _check() async {
    if (_busy) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    CareRequest? latest;
    try {
      latest = await widget.repository.request(widget.request.id);
      if (!mounted) return;
      if (latest == null) {
        setState(() => _error = '요청을 찾을 수 없습니다. 목록을 새로고침해 주세요.');
      } else if (latest.status == 'answered') {
        setState(() {
          _saved = latest;
          _uncertain = false;
        });
      } else if (latest.status == 'pending' && !_closed) {
        setState(() {
          _uncertain = false;
          _error = '서버에서 아직 대기 중인 요청으로 조회됩니다. 내용을 확인한 뒤 전송해 주세요.';
        });
      } else {
        setState(() {
          _closed = true;
          _error = '종료된 요청입니다. 목록을 새로고침해 주세요.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
    if (latest != null && latest.status != 'pending' && mounted) {
      await _changed(
        latest.status == 'answered' ? '서버에서 처리 완료를 확인했습니다.' : '요청 상태를 갱신했습니다.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.repository.auth,
    builder: (context, _) {
      _trackDraft();
      return Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_saved != null) ...[
              const Text(
                '처리 완료',
                style: TextStyle(color: teal, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                _saved!.answer ?? '저장된 답변 정보가 없습니다.',
                style: const TextStyle(height: 1.6),
              ),
            ] else ...[
              if (widget.request.options.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: widget.request.options.indexed
                      .map(
                        (entry) => ChoiceChip(
                          key: ValueKey(
                            'answer-option-${widget.request.id}-${entry.$1}',
                          ),
                          label: Text(entry.$2),
                          selected: _option == entry.$2,
                          onSelected: _busy || _uncertain || _closed
                              ? null
                              : (_) => setState(() {
                                  _option = entry.$2;
                                  _error = null;
                                }),
                        ),
                      )
                      .toList(),
                )
              else
                TextFormField(
                  key: ValueKey('answer-input-${widget.request.id}'),
                  controller: _text,
                  readOnly: _busy || _uncertain || _closed,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 2000,
                  decoration: InputDecoration(
                    labelText: _guardian ? '답변' : '확인 결과',
                    hintText: _guardian
                        ? '질문에 대한 답변을 입력하세요'
                        : '현장에서 확인한 내용을 입력하세요',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? '내용을 입력해 주세요.'
                      : null,
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: ErrorNotice(_error!),
                ),
              const SizedBox(height: 12),
              if (_uncertain || _closed)
                OutlinedButton.icon(
                  key: ValueKey('check-answer-${widget.request.id}'),
                  onPressed: _busy ? null : _check,
                  icon: const Icon(Icons.sync),
                  label: const Text('요청 상태 확인'),
                )
              else
                FilledButton(
                  key: ValueKey('submit-answer-${widget.request.id}'),
                  onPressed: _busy ? null : _submit,
                  child: Text(
                    _sending
                        ? '저장 중…'
                        : _guardian
                        ? '답변 보내기'
                        : '확인 결과 저장',
                  ),
                ),
            ],
          ],
        ),
      );
    },
  );
}

class CompletedRequests extends StatefulWidget {
  const CompletedRequests({
    super.key,
    required this.repository,
    this.residentId,
    this.globalOnly = false,
    this.title = '처리 완료 기록 보기',
    this.revision,
  });
  final CareRepository repository;
  final int? residentId;
  final bool globalOnly;
  final String title;
  final Object? revision;
  @override
  State<CompletedRequests> createState() => _CompletedRequestsState();
}

class _CompletedRequestsState extends State<CompletedRequests> {
  @override
  void didUpdateWidget(covariant CompletedRequests oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_expanded && oldWidget.revision != widget.revision) _load();
  }

  bool _expanded = false;
  bool _loading = false;
  List<CareRequest>? _items;
  String? _error;
  int _limit = 5;
  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await widget.repository.requests(status: 'answered');
      final filtered = all
          .where(
            (r) => widget.globalOnly
                ? r.residentId == null
                : widget.residentId == null ||
                      r.residentId == widget.residentId,
          )
          .toList();
      if (mounted) setState(() => _items = filtered);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextButton.icon(
        key: ValueKey('history-${widget.residentId}-${widget.globalOnly}'),
        onPressed: () {
          setState(() => _expanded = !_expanded);
          if (_expanded) _load();
        },
        icon: Icon(_expanded ? Icons.expand_less : Icons.history),
        label: Text(widget.title),
      ),
      if (_expanded) ...[
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) ...[
          ErrorNotice(_error!),
          TextButton(onPressed: _load, child: const Text('처리 기록 다시 불러오기')),
        ],
        if (_items != null && _items!.isEmpty && _error == null && !_loading)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('처리 완료 기록이 없습니다.'),
          ),
        if (_items != null)
          for (final request in _items!.take(_limit))
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0EB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request.text,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '저장된 답변 · ${request.answer ?? '답변 정보 없음'}',
                    style: const TextStyle(height: 1.6),
                  ),
                  if (request.answeredAt != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        displayTime(request.answeredAt!),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF637975),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        if ((_items?.length ?? 0) > _limit)
          TextButton(
            onPressed: () => setState(() => _limit += 5),
            child: const Text('처리 기록 더 보기'),
          ),
      ],
    ],
  );
}

class NoteComposer extends StatefulWidget {
  const NoteComposer({
    super.key,
    required this.repository,
    required this.resident,
    required this.onSaved,
    required this.onCheck,
  });
  final CareRepository repository;
  final Resident resident;
  final Future<void> Function() onSaved;
  final Future<void> Function() onCheck;
  @override
  State<NoteComposer> createState() => _NoteComposerState();
}

class _NoteComposerState extends State<NoteComposer> {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  bool _expanded = false;
  bool _sending = false;
  bool _checking = false;
  bool _uncertain = false;
  String? _error;
  bool _saved = false;
  @override
  void dispose() {
    widget.repository.auth.holdUpdates(this, false);
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_sending ||
        widget.repository.auth.saving ||
        _uncertain ||
        !_form.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    var saved = false;
    try {
      await widget.repository.saveObservation(widget.resident.id, _text.text);
      saved = true;
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _uncertain = e.uncertain;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = '저장 결과를 확인하지 못했습니다. 관찰 기록을 먼저 확인해 주세요.';
          _uncertain = true;
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (saved && mounted) {
      setState(() {
        _saved = true;
        _expanded = false;
        _text.clear();
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('현장 메모가 저장되었습니다.')));
      try {
        await widget.onSaved();
      } catch (_) {
        if (mounted) setState(() => _error = '저장은 완료되었습니다. 관찰 기록을 다시 불러와 주세요.');
      }
    }
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      await widget.onCheck();
    } catch (_) {
      if (mounted) {
        setState(() => _error = '관찰 기록을 불러오지 못했습니다. 연결을 확인한 뒤 다시 확인해 주세요.');
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.repository.auth.user?.role != UserRole.staff) {
      return const SizedBox.shrink();
    }
    return AnimatedBuilder(
      animation: widget.repository.auth,
      builder: (context, _) {
        widget.repository.auth.holdUpdates(this, _expanded);
        final busy = _sending || _checking || widget.repository.auth.saving;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_saved)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  '현장 메모를 저장했습니다.',
                  style: TextStyle(color: teal, fontWeight: FontWeight.w700),
                ),
              ),
            if (!_expanded)
              OutlinedButton.icon(
                key: ValueKey('note-open-${widget.resident.id}'),
                onPressed: busy
                    ? null
                    : () => setState(() {
                        _expanded = true;
                        _saved = false;
                        _error = null;
                        _uncertain = false;
                      }),
                icon: const Icon(Icons.edit_note),
                label: const Text('현장 메모 작성'),
              )
            else
              Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '현장 메모 · ${widget.resident.name}님',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: ValueKey('note-input-${widget.resident.id}'),
                      controller: _text,
                      readOnly: busy || _uncertain,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        hintText: '현장에서 확인한 내용을 기록하세요',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? '메모 내용을 입력해 주세요.'
                          : null,
                    ),
                    if (_error != null) ErrorNotice(_error!),
                    if (_uncertain)
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text(
                          '같은 메모를 다시 저장하기 전에 관찰 기록을 확인해 주세요. 작성한 내용은 그대로 보관됩니다.',
                          style: TextStyle(fontSize: 12, height: 1.6),
                        ),
                      ),
                    const SizedBox(height: 14),
                    if (_uncertain)
                      OutlinedButton(
                        key: ValueKey('note-check-${widget.resident.id}'),
                        onPressed: busy ? null : _check,
                        child: const Text('관찰 기록 확인'),
                      )
                    else
                      FilledButton(
                        key: ValueKey('note-save-${widget.resident.id}'),
                        onPressed: busy ? null : _save,
                        child: Text(_sending ? '저장 중…' : '메모 저장'),
                      ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              _expanded = false;
                              _text.clear();
                              _uncertain = false;
                              _error = null;
                            }),
                      child: const Text('작성 닫기'),
                    ),
                  ],
                ),
              ),
            if (!_expanded && _error != null) ErrorNotice(_error!),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}
