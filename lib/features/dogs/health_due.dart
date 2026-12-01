import '../../data/dog_archive.dart';
import '../../data/models/dog.dart';
import '../../data/models/enums.dart';
import '../../data/models/health_record.dart';

/// Un solo record per (cane, tipo, descrizione normalizzata): il più recente
/// per `data`. La descrizione distingue vaccini concorrenti (rabbia, ...).
/// Un rinnovo più recente sostituisce il precedente anche se non ha una
/// nuova scadenza, così il vecchio record non risulta più «scaduto».
/// A parità di data vince l'id maggiore (risultato deterministico).
List<HealthRecord> latestHealthPerDogAndType(List<HealthRecord> records) {
  final latest = <(String, HealthTipo, String), HealthRecord>{};
  for (final record in records) {
    final key = (record.dogId, record.tipo, _normalize(record.descrizione));
    final current = latest[key];
    if (current == null || _isNewer(record, current)) {
      latest[key] = record;
    }
  }
  return latest.values.toList();
}

String _normalize(String text) =>
    text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

bool _isNewer(HealthRecord a, HealthRecord b) {
  final byDate = a.data.compareTo(b.data);
  if (byDate != 0) {
    return byDate > 0;
  }
  return a.id.compareTo(b.id) > 0;
}

/// Archiviati, adottati, deceduti, trasferiti e restituiti non ricevono
/// promemoria sanitari; stallo, cura e preaffido sì.
bool dogRicevePromemoria(Dog dog) => !dogInArchivio(dog);

/// Record sanitari con scadenza che generano promemoria o avvisi:
/// ultimo per (cane, tipo), con scadenza, di un cane non in archivio.
List<HealthRecord> promemoriaSanitari(
  List<Dog> dogs,
  List<HealthRecord> records,
) {
  final byId = {for (final dog in dogs) dog.id: dog};
  return [
    for (final record in latestHealthPerDogAndType(records))
      if (record.prossimaScadenza != null &&
          byId[record.dogId] != null &&
          dogRicevePromemoria(byId[record.dogId]!))
        record,
  ];
}
