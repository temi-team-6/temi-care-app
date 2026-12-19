import 'package:flutter/foundation.dart';

import 'care_models.dart';
import 'care_repository.dart';

class DashboardController extends ChangeNotifier {
  DashboardController(this.repository);
  final CareRepository repository;
  DashboardData? data;
  String? error;
  bool loading = false;
  bool _disposed = false;
  int? selectedId;

  /// Pending requests that appeared since the previous successful load.
  /// Detected from REST data only (never from WebSocket payloads), so the
  /// first load sets a baseline and never announces existing requests.
  List<CareRequest> arrivals = const [];
  Set<int>? _knownPending;

  /// Sessions that finished (completed or aborted) since the previous load,
  /// also derived from REST data only. Tracked per resident so a resident
  /// whose trend failed to load is never announced from an empty baseline.
  List<FinishedSession> finished = const [];
  final Map<int, Map<int, String>> _knownSessions = {};

  /// Sessions that started since the previous load (a card was tapped).
  /// Staff only show these; a quieter notice than [finished].
  List<FinishedSession> started = const [];

  List<FinishedSession> takeStarted() {
    final items = started;
    started = const [];
    return items;
  }

  List<FinishedSession> takeFinished() {
    final items = finished;
    finished = const [];
    return items;
  }

  List<CareRequest> takeArrivals() {
    final items = arrivals;
    arrivals = const [];
    return items;
  }
  void select(int id) {
    selectedId = id;
    notifyListeners();
  }

  Future<void> load({bool Function()? canApply}) async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final updated = await repository.dashboard();
      if (_disposed || (canApply != null && !canApply())) return;
      data = updated;
      _trackArrivals(updated);
      _trackFinished(updated);
      if (!updated.residents.any((r) => r.resident.id == selectedId)) {
        selectedId = updated.residents.isEmpty
            ? null
            : updated.residents.first.resident.id;
      }
    } catch (e) {
      if (!_disposed) error = errorMessage(e);
    } finally {
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void _trackArrivals(DashboardData updated) {
    final requests = updated.requests;
    if (requests == null) return; // Request list failed; keep the baseline.
    final pending = requests.where((r) => r.status == 'pending').toList();
    final known = _knownPending;
    if (known != null) {
      // Digest-priority requests wait for the daily summary instead.
      final fresh = pending
          .where((r) => !known.contains(r.id) && r.priority != 'digest')
          .toList()
        ..sort((a, b) => a.rank.compareTo(b.rank));
      if (fresh.isNotEmpty) arrivals = [...fresh, ...arrivals];
    }
    _knownPending = pending.map((r) => r.id).toSet();
  }

  void _trackFinished(DashboardData updated) {
    final fresh = <FinishedSession>[];
    final begun = <FinishedSession>[];
    for (final summary in updated.residents) {
      final sessions = summary.sessions;
      if (sessions == null) continue; // Trend failed; keep the old baseline.
      final id = summary.resident.id;
      final known = _knownSessions[id];
      if (known != null) {
        for (final session in sessions) {
          final ended =
              session.status == 'completed' || session.status == 'aborted';
          if (ended && known[session.id] != session.status) {
            fresh.add(FinishedSession(summary.resident, session));
          } else if (session.status == 'active' &&
              !known.containsKey(session.id)) {
            begun.add(FinishedSession(summary.resident, session));
          }
        }
      }
      _knownSessions[id] = {for (final s in sessions) s.id: s.status};
    }
    if (fresh.isNotEmpty) {
      fresh.sort((a, b) => b.session.startedAt.compareTo(a.session.startedAt));
      finished = [...fresh, ...finished];
    }
    if (begun.isNotEmpty) {
      begun.sort((a, b) => b.session.startedAt.compareTo(a.session.startedAt));
      started = [...begun, ...started];
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class FinishedSession {
  const FinishedSession(this.resident, this.session);
  final Resident resident;
  final SessionRecord session;
  bool get aborted => session.status == 'aborted';
}
