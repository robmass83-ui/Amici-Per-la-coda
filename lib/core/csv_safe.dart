/// Neutralizza l'iniezione di formule nei CSV aperti con Excel: un testo che
/// inizia con `= + - @` o con tabulazione / ritorno a capo viene preceduto da
/// un apice, poi si applica l'escaping delle virgolette.
/// Da usare SOLO sui campi testuali, mai sugli importi numerici.
String csvSafe(String v) {
  if (v.isEmpty) {
    return v;
  }
  const dangerous = {'=', '+', '-', '@', '\t', '\r'};
  return dangerous.contains(v[0]) ? "'$v" : v;
}

/// [csvSafe] seguito dall'escaping CSV: racchiude tra virgolette e raddoppia
/// le virgolette interne se il valore contiene [separator], virgolette o
/// ritorni a capo.
String csvField(String value, {String separator = ';'}) {
  final safe = csvSafe(value);
  if (safe.contains(separator) ||
      safe.contains('"') ||
      safe.contains('\n') ||
      safe.contains('\r')) {
    return '"${safe.replaceAll('"', '""')}"';
  }
  return safe;
}
