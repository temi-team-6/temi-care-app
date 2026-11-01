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

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
