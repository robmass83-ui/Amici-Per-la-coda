import 'package:amici_per_la_coda/data/data_providers.dart';
import 'package:amici_per_la_coda/data/repositories/auth_repository.dart';
import 'package:amici_per_la_coda/data/models/dog.dart';
import 'package:amici_per_la_coda/features/auth/auth_providers.dart';
import 'package:amici_per_la_coda/features/dogs/dogs_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_dog_repository.dart';

class _CountingDogs extends InMemoryDogRepository {
  int watches = 0;

  @override
  Stream<List<Dog>> watchAll() {
    watches++;
    return super.watchAll();
  }
}

class _TestUser extends Notifier<AuthUser?> {
  @override
  AuthUser? build() => null;

  // ignore: use_setters_to_change_properties
  void set(AuthUser? u) => state = u;
}

final _testUser = NotifierProvider<_TestUser, AuthUser?>(_TestUser.new);

void main() {
  test('dogsStreamProvider si ricrea al cambio utente', () async {
    final repo = _CountingDogs();
    final container = ProviderContainer(
      overrides: [
        dogRepositoryProvider.overrideWith((ref) => repo),
        signedInUserProvider.overrideWith((ref) => ref.watch(_testUser)),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(dogsStreamProvider, (_, _) {});
    addTearDown(sub.close);
    const a = AuthUser(uid: 'a', email: 'a@example.test');
    const b = AuthUser(uid: 'b', email: 'b@example.test');

    container.read(_testUser.notifier).set(a);
    await container.pump();
    final afterA = repo.watches;
    container.read(_testUser.notifier).set(null);
    await container.pump();
    container.read(_testUser.notifier).set(b);
    await container.pump();

    expect(repo.watches, greaterThan(afterA));
    // Senza utente nessun listener: solo il login di b ne apre uno nuovo.
    expect(repo.watches, afterA + 1);
  });

  test('senza utente non apre il listener e resta in caricamento', () async {
    final repo = _CountingDogs();
    final container = ProviderContainer(
      overrides: [
        dogRepositoryProvider.overrideWith((ref) => repo),
        signedInUserProvider.overrideWith((ref) => ref.watch(_testUser)),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(dogsStreamProvider, (_, _) {});
    addTearDown(sub.close);

    await container.pump();
    await Future<void>.delayed(Duration.zero);

    expect(repo.watches, 0);
    expect(container.read(dogsStreamProvider).isLoading, isTrue);
    expect(container.read(dogsStreamProvider).hasValue, isFalse);
  });
}
