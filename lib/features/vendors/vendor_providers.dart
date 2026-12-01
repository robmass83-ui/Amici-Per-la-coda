import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/data_providers.dart';
import '../auth/auth_providers.dart';
import '../../data/models/vendor.dart';

final vendorsStreamProvider = StreamProvider<List<Vendor>>((ref) {
  // Riparte al cambio utente: i listener morti al signOut non si riattivano da soli.
  ref.watch(signedInUserProvider.select((u) => u?.uid));
  final repo = ref.watch(vendorRepositoryProvider);
  if (repo == null) {
    return Stream.value(const <Vendor>[]);
  }
  return repo.watchAll();
});
