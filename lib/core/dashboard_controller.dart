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
      final fresh = pending.where((r) => !known.contains(r.id)).toList()
        ..sort((a, b) => a.rank.compareTo(b.rank));
      if (fresh.isNotEmpty) arrivals = [...fresh, ...arrivals];
    }
    _knownPending = pending.map((r) => r.id).toSet();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
