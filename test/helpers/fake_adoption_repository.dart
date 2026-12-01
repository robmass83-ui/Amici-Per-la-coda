import 'dart:async';

import 'package:amici_per_la_coda/data/models/adoption.dart';
import 'package:amici_per_la_coda/data/models/dog.dart';
import 'package:amici_per_la_coda/data/repositories/data_repositories.dart';

class InMemoryAdoptionRepository implements AdoptionRepository {
  InMemoryAdoptionRepository([List<Adoption> items = const [], this.dogs])
    : _items = List.of(items);

  /// Repository cani su cui `saveAdoptionAndDog` scrive il cane (come il
  /// batch di Firestore). `pumpApp` lo collega a quello dell'app.
  DogRepository? dogs;

  final List<Adoption> _items;
  final _controller = StreamController<List<Adoption>>.broadcast();

  List<Adoption> get items => List.unmodifiable(_items);

  Future<void> removePrefixed(String prefix) async {
    _items.removeWhere((item) => item.id.startsWith(prefix));
    _controller.add(List<Adoption>.unmodifiable(_items));
  }

  @override
  Stream<List<Adoption>> watchAll() async* {
    yield List<Adoption>.unmodifiable(_items);
    yield* _controller.stream;
  }

  @override
  Future<Adoption?> getById(String id) async {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> save(Adoption adoption) async {
    _items.removeWhere((item) => item.id == adoption.id);
    _items.add(adoption);
    _controller.add(List<Adoption>.unmodifiable(_items));
  }

  @override
  Future<void> saveAdoptionAndDog(Adoption adoption, Dog dog) async {
    await save(adoption);
    await dogs?.save(dog);
  }

  @override
  Future<void> delete(String id) async {
    _items.removeWhere((item) => item.id == id);
    _controller.add(List<Adoption>.unmodifiable(_items));
  }
}
