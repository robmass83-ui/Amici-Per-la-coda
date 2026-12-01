# Correzioni audit — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Correggere i problemi dell'audit (privacy, token, perdita dati, bug medi e minori) senza danneggiare i dati esistenti né i telefoni con la 1.0.5.

**Architecture:** Un branch `fix/audit-2026-12` con task sequenziali, un commit per task. Ogni task è TDD con fake in memoria (`test/helpers/fake_*`) o `FakeFirebaseFirestore`. Le regole si testano sull'emulatore. Le azioni esterne (deploy, release, force-push, pulizia della produzione) sono nel Task 15 e richiedono un sì esplicito dell'utente.

**Tech Stack:** Flutter 3 / Dart 3.13, Riverpod 3, go_router, cloud_firestore, firebase_auth, flutter_local_notifications; Node `@firebase/rules-unit-testing`.

**Spec:** `docs/superpowers/specs/2026-12-01-correzioni-audit-design.md`. Report sorgente, fuori dal repo: `D:\Amici per la coda\AUDIT-2026-12-01.md`.

## Global Constraints

- **Compatibilità 1.0.5 ↔ 1.0.6:** solo campi opzionali nuovi, nessun campo rinominato o rimosso dai documenti, gli ID esistenti non cambiano.
- **Formato ID:** `prefisso_<micro>_<suffisso>`. Il prefisso resta il primo segmento (`seed_ids.dart`).
- **Testi utente:** italiano; date `dd/MM/yyyy`.
- **Test:** niente dati reali. Solo fake, `FakeFirebaseFirestore`, emulatore con project id `demo-*`.
- **Firebase reale:** nessun comando contro il progetto `amici-per-la-coda` prima del Task 15.
- **Ogni task finisce con:**
  - `flutter analyze` → «No issues found!»;
  - `flutter test` → tutti verdi;
  - se tocca `backend/`: `cd backend && npx firebase emulators:exec --only firestore --project demo-audit "npm run test:rules"` → 0 fail.
- **Commit:** messaggi in italiano, stile del repo (`fix:`, `feat:`, `test:`, `chore:`), con la riga `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **Rientro in primo piano dopo ore:** creare un cane dopo che l'app è stata in background dal giorno prima deve produrre un ID nuovo e date di oggi. → test nel Task 3.
2. **Cane modificato con la 1.0.6 mentre un altro telefono carica foto:** `fotoCount` e `fotoCopertinaId` non devono tornare indietro. → test nel Task 5.
3. **Logout offline con scritture in coda:** non si devono perdere inserimenti. → test nel Task 7.
4. **Cane con un vaccino scaduto e uno rinnovato:** nessun promemoria «scaduto». → test nel Task 8.
5. **Scrittura legittima della 1.0.5 dopo le regole nuove** (profilo proprio, nota, frammenti dei documenti del cane): deve passare. → test nel Task 13.

---

### Task 1: Togliere i file con dati personali dal tracking (B1, parte locale)

**Files:**
- Modify: `.gitignore`
- Untrack (`git rm --cached`, i file restano sul disco): `docs/documenti-cani.zip`, `import/cani_facebook.csv`, `import/cani_rifugio.csv`, `import/foto_facebook.csv`, `backend/scripts/cani.csv`
- Possibly create: `tool/import/fixtures/*.csv` sintetici (nomi «CaneTest1»…, nessun telefono)

- [ ] **Step 1:** `grep -rn "cani_rifugio\|cani_facebook\|foto_facebook\|scripts/cani.csv\|documenti-cani.zip" lib test tool backend` e annotare quali test li leggono.
- [ ] **Step 2:** Per ogni test che li legge, creare una fixture sintetica con le stesse colonne e puntare il test alla fixture.
- [ ] **Step 3:** `git rm --cached` sui 5 percorsi e aggiunta a `.gitignore` sotto il commento `# Dati personali reali: mai nel repo pubblico`.
- [ ] **Step 4:** Verifiche:
  - `git ls-files | grep -E "documenti-cani|import/.*\.csv|scripts/cani.csv"` → vuoto;
  - i file esistono ancora sul disco (`ls`);
  - `flutter test` e `node --test tool/import/*.test.mjs` (da `tool/import`) → verdi.
- [ ] **Step 5:** Commit `chore: togli dal repo i file con dati personali`.

### Task 2: Niente token di autenticazione in Firestore (B2)

**Files:**
- Modify:
  - `lib/features/volunteers/volunteer_account_service.dart` (rimuovere `_rememberRefreshToken`, `_captureAndStoreRefreshToken` e le loro chiamate alle righe ~101, ~233-238 e nel cambio password; in `deleteVolunteer` niente lettura o cancellazione del token)
  - `lib/data/repositories/*` e `lib/data/firestore/firestore_repositories.dart:843-873` (rimuovere `saveAuthRefreshToken`, `getAuthRefreshToken`, `deleteAuthRefreshToken` da interfaccia, implementazione e `test/helpers/fake_volunteer_repository.dart`)
  - `lib/data/repositories/auth_repository.dart` e `firebase_auth_repository.dart` (rimuovere `captureRefreshToken`; `deleteUserAccount` resta, chiamato con `refreshToken: null`)
  - il messaggio di errore «email già in uso» alla creazione del volontario
  - `backend/scripts/export_firestore_json.mjs` (escludere la collezione `authTokens`)
  - `backend/firestore.rules:30-35` → `allow read, write: if false;`
- Test:
  - `test/features/volunteers/…` esistenti, da adattare;
  - `backend/tests/volunteers.rules.test.mjs`;
  - `backend/tests/export_firestore_json.test.mjs`.

**Interfaces:** Produces: nessuna API token. `VolunteerAccountService.deleteVolunteer(...)` mantiene la firma attuale.

- [ ] **Step 1: Test che falliscono.**
  - `login non salva nessun token`: dopo `recordLogin` con password, il fake volontari non ha ricevuto scritture di token. Il metodo non esiste più, quindi il test verifica che il fake auth non riceva chiamate al secondo sign-in REST.
  - Regole: `authTokens: nessuno legge o scrive, nemmeno il presidente`, con `assertFails` su get e set da presidente e da owner.
  - Export: `export esclude authTokens`.
  - Creazione con email già usata → `VolunteerAccountException`, il cui messaggio contiene `Firebase console` e `Authentication`.
- [ ] **Step 2:** Eseguire i test → FAIL.
- [ ] **Step 3:** Implementare le rimozioni e la modifica delle regole.
- [ ] **Step 4:** Eseguire `flutter test` e i test delle regole → PASS.
- [ ] **Step 5:** Commit `fix: non salvare più i token di accesso in Firestore`.

### Task 3: Orologio che avanza e ID univoci (B3)

**Files:**
- Modify: `lib/core/new_id.dart`, `lib/features/dogs/dogs_providers.dart:29`, `lib/main.dart` o `lib/app.dart` (osservatore del ciclo di vita)
- Create: `lib/core/clock.dart`
- Modify: tutte le scritture che usano `ref.read(dogListNowProvider)` per **salvare** (ID, audit, storico, date di default salvate). Lista di partenza: `grep -rn "dogListNowProvider" lib`, 55 occorrenze. Le letture per la sola visualizzazione possono restare su `dogListNowProvider`.
- Test: `test/core/new_id_test.dart`, `test/core/clock_test.dart`

**Interfaces:**
- Produces:
  - `final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);` in `lib/core/clock.dart`;
  - `String newEntityId(String prefix, DateTime now, {int index = 0})`, stessa firma, output `'${prefix}_${now.microsecondsSinceEpoch}_$index$rand'` con `rand` = 4 caratteri `[0-9a-z]` da `Random.secure()`;
  - `dogListNowProvider` resta `Provider<DateTime>`, ma viene invalidato da `AppLifecycleState.resumed` e da un `Timer` alla prossima mezzanotte locale (registrati in un widget o osservatore della shell).

- [ ] **Step 1: Test.**
  - `newEntityId con lo stesso now dà ID diversi` (100 chiamate → 100 ID distinti).
  - `newEntityId conserva il prefisso`: `id.split('_').first == 'dog'`.
  - `dogListNowProvider si aggiorna dopo invalidate`.
  - `due cani creati nella stessa sessione restano due`: `ProviderContainer` + fake dog repo, si salva due volte con il flusso di `new_dog_submit.dart` → 2 cani.
  - Review Focus 1: si fa un override di `clockProvider` con un orologio che avanza di un giorno tra due submit → il secondo cane ha `createdAt` del giorno dopo.
- [ ] **Step 2:** Eseguire → FAIL.
- [ ] **Step 3:** Implementare. Nelle scritture si sostituisce `ref.read(dogListNowProvider)` con `ref.read(clockProvider)()` letto **al momento del salvataggio**, non in `initState`. Le date di default mostrate nei form possono restare dal provider di visualizzazione.
- [ ] **Step 4:** `flutter test` → PASS. I test esistenti che sovrascrivono `dogListNowProvider` per fissare le date devono sovrascrivere anche `clockProvider` dove serve.
- [ ] **Step 5:** Commit `fix: ora reale nei salvataggi e ID sempre univoci`.

### Task 4: Famiglia collegata ed export PDF (B4a, B4b)

**Files:**
- Modify:
  - `lib/data/models/adoption.dart` (campo opzionale `String? tipo`, letto e scritto da `fromMap` e `toMap` solo se non null)
  - `lib/features/adoptions/family_link.dart` (`familyLinkAdoption` imposta `tipo: 'famiglia'`)
  - `lib/features/dogs/…/dog_adozione_tab.dart:54,59,171,344-355`
  - `lib/features/dogs/export/adoption_export.dart:102-113`
- Test: `test/features/adoptions/family_link_test.dart`, `test/features/dogs/adoption_export_test.dart`

**Interfaces:**
- `bool isFamilyLink(Adoption a)` → `a.tipo == 'famiglia' || (a.storicoStati.isEmpty && a.referenteId.isEmpty && a.questionario == emptyQuestionario)`. Se `Questionario` non ha `==`, si confrontano i campi.
- `Adoption? familyLinkOf(List<Adoption> items, String dogId)` considera solo i record con `isFamilyLink`.
- `replaceDogFamily(...)`: stessa firma, cancella solo i record con `isFamilyLink`.

- [ ] **Step 1: Test.**
  - `replaceDogFamily non cancella una richiesta vera`: esistono una richiesta con `storicoStati` non vuoto e un legame legacy → dopo l'operazione resta la richiesta, il legame legacy è sostituito.
  - `familyLinkOf ignora le richieste vere`.
  - `tipo sopravvive a toMap/fromMap`.
  - `un documento senza tipo si legge`.
  - Widget: `Scollega chiede conferma`; con Annulla non si cancella nulla.
  - Export: `PDF con dati salute anche se il tab Salute non è aperto`. Si invoca la funzione che costruisce i dati dell'export con fake health e weight popolati, senza nessun listener attivo → la lista vaccini non è vuota.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implementare. L'export usa `await ref.read(healthRepositoryProvider).watchByDog(id).first`; per i pesi vale lo stesso, con i nomi effettivi dei provider di repository.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `fix: collega famiglia non cancella richieste vere; PDF con dati sanitari`.

### Task 5: Salvataggio del cane senza sovrascrivere foto e peso (B4c, B4d)

**Files:**
- Modify:
  - `lib/data/repositories/data_repositories.dart` (`DogRepository`: aggiungere `Future<void> create(Dog dog);`)
  - `lib/data/firestore/firestore_repositories.dart:77` (`save` = `set(map senza ['pesoKg','fotoCopertinaId','fotoCount'], SetOptions(merge: true))`; `create` = `set(dog.toMap())`)
  - `:338-345` (il peso aggiorna `dogs.pesoKg` solo se `weight.data` è ≥ della data di ogni altro peso del cane)
  - `test/helpers/fake_dog_repository.dart` (stessa semantica di merge)
  - `new_dog_submit.dart` usa `create`
  - «Duplica cane» (`dog_detail_page.dart:177-188`) usa `create`
- Test: `test/data/firestore_dog_repository_test.dart` con `FakeFirebaseFirestore`

- [ ] **Step 1: Test.**
  - Review Focus 2, `save non riporta indietro fotoCount`: il documento ha `fotoCount: 3` e `fotoCopertinaId: 'p9'`; si fa `save` di un `Dog` con `fotoCount 1` e `fotoCopertinaId null` → nel documento restano 3 e `'p9'`.
  - `save svuota un campo svuotato dall'utente`: `note` da `'x'` a null → null.
  - `create scrive tutti i campi`.
  - `peso storico non diventa peso attuale`: esistono pesi del 10/11 (20 kg) e del 1/12 (22 kg); salvando un peso del 5/11 (18 kg) `pesoKg` resta 22.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implementare.
- [ ] **Step 4:** PASS. `flutter test` completo verde: i fake aggiornati non devono rompere gli altri test.
- [ ] **Step 5:** Commit `fix: salvare il cane non annulla foto e peso aggiunti altrove`.

### Task 6: Stream che ripartono dopo il cambio utente (B5, parte 1)

**Files:**
- Modify:
  - `lib/core/firestore_codec.dart:248-266` (`SharedQuerySnapshots`: dopo un errore, la prossima `listen` richiama `_start`)
  - `lib/features/dogs/dogs_providers.dart:21` e gli altri `StreamProvider` non-autoDispose globali (`grep -rn "StreamProvider<" lib | grep -v autoDispose`): aggiungere `ref.watch(signedInUserProvider)` come prima riga, così ripartono al cambio di utente.
- Test: `test/core/shared_query_snapshots_test.dart`, `test/features/auth/relogin_streams_test.dart`

- [ ] **Step 1: Test.**
  - `SharedQuerySnapshots riparte dopo un errore`: la sorgente emette un errore → un nuovo listener riceve i dati di una seconda sottoscrizione alla sorgente.
  - `dogsStreamProvider si ricrea al cambio utente`: si fa un override di `signedInUserProvider` con utente A, poi null, poi B → `watchAll` viene chiamato di nuovo.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implementare.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `fix: le liste si ricaricano dopo logout e nuovo login`.

### Task 7: Login, gate dell'account e logout (B5, parte 2)

**Files:**
- Modify:
  - `lib/router.dart:179-181,525-528` (volontario non attivo, o errore permission-denied sullo stream volontari → redirect alla rotta di `AccountBlockedPage`; il resto dell'abbinamento per email e UID resta com'è)
  - `lib/features/auth/login_page.dart:268-288` (catch di qualsiasi eccezione di `recordLogin`, con il login che resta valido; `ultimoAccesso: ref.read(clockProvider)()`)
  - `lib/features/auth/auth_providers.dart` o il punto di sign-out. Prima del `signOut`:
    1. `LocalNotifications.cancelAll()`;
    2. `waitForPendingWrites()` con timeout di 10 s; se scade, dialogo «Ci sono modifiche non ancora inviate. Connettiti a internet prima di uscire.» con [Esci comunque] [Annulla];
    3. dopo il `signOut`, `FirebaseFirestore.instance.terminate()` + `clearPersistence()` in try/catch.
  - Su web e su desktop si salta `clearPersistence` se non è supportato (catch).
- Test: `test/features/auth/logout_test.dart`, `test/router_blocked_test.dart`

**Interfaces:** Consumes: `clockProvider` (Task 3). Produces: `Future<bool> performLogout(WidgetRef ref, BuildContext context)`, che restituisce false se l'utente annulla.

- [ ] **Step 1: Test.**
  - `logout cancella le notifiche`.
  - Review Focus 3, `logout con scritture in coda chiede conferma e non esce se si annulla`. Il fake di `waitForPendingWrites` non completa mai; serve un'astrazione iniettabile, ad esempio `PendingWritesFlusher`.
  - `volontario non attivo va alla pagina bloccata`.
  - `login riuscito anche se recordLogin lancia FirebaseException`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implementare.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `fix: logout pulito e account non attivo con messaggio`.

### Task 8: Notifiche e promemoria sanitari (B6)

**Files:**
- Modify:
  - `lib/core/local_notifications.dart:121-137` (try/catch per voce, salto se `when.isBefore(now)` e la voce non è ripetuta, fallback a `AndroidScheduleMode.inexactAllowWhileIdle` su `PlatformException`)
  - `lib/features/notifications/app_runtime_listener.dart:101` (ora da `clockProvider`)
  - `lib/features/notifications/local_notification_plan.dart:94,272-276`
  - `lib/features/dashboard/home_aggregators.dart:266`
  - `lib/features/notifications/notice_aggregators.dart:107`
  - `lib/features/calendar/calendar_events.dart:179`
- Create: `lib/features/dogs/health_due.dart`
- Test: `test/features/notifications/health_due_test.dart`, `test/core/local_notifications_schedule_test.dart`

**Interfaces:**
- Produces:
  - `List<HealthRecord> latestHealthPerDogAndType(List<HealthRecord> records)`: un record per coppia (dogId, tipo), il più recente per `data`;
  - `bool dogRicevePromemoria(Dog dog) => !dogInArchivio(dog);`. `dogInArchivio` esclude già archiviati, adottati, deceduti, trasferiti e restituiti; è la decisione della spec, restituito incluso negli esclusi come fa già l'archivio.
- ID delle notifiche: base per tipo (`healthBase = 2000`, `appointmentBase = 5000`, ecc., usando le basi già presenti se esistono) + indice nella lista ordinata per (data, id). Niente `hashCode`.

- [ ] **Step 1: Test.**
  - Review Focus 4, `vaccino rinnovato non genera promemoria scaduto`.
  - `cane adottato non genera promemoria`.
  - `cane in stallo con struttura genera promemoria`.
  - `scheduleAll continua dopo una voce che lancia`: un fake plugin lancia alla seconda voce → la terza viene programmata.
  - `voce nel passato saltata`.
  - `ID notifiche senza collisioni per 500 record`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implementare. I quattro punti chiamano la funzione condivisa; i `_liveDog` locali si sostituiscono con `dogRicevePromemoria`, solo per i promemoria sanitari.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `fix: promemoria sanitari corretti e programmazione robusta`.

### Task 9: Adozioni e statistiche (B7)

**Files:**
- Modify:
  - `lib/features/stats/stats_aggregators.dart:107` e `lib/features/dashboard/home_aggregators.dart:186` (via `DateTime? dataAdozione(Adoption a)`, nuova funzione in `lib/features/adoptions/adoption_labels.dart`: la data della voce `stato == adottato && evento == null`; null se assente)
  - `adoption_flow.dart:167` (`adottabile = true` solo se `!dogInArchivio(dog)`)
  - `adoption_detail_page.dart:238-263` e `affido_page.dart:441-448` (scrittura di adozione + cane in un `WriteBatch`, tramite `Future<void> saveAdoptionAndDog(Adoption a, Dog d)` su `AdoptionRepository`, implementato anche nel fake; `catch (e)` generico → SnackBar «Salvataggio non riuscito: riprova»; banner con il nome dell'`autoreId` della voce, risolto dalla lista volontari)
- Test: `test/features/adoptions/adoption_dates_test.dart`, `adoption_flow_test.dart` esistente

- [ ] **Step 1: Test.**
  - `adozione di dicembre resta a dicembre anche con modulo inviato a gennaio`.
  - `rifiuto non rende adottabile un cane adottato`.
  - `errore nel salvataggio mostra messaggio`.
  - `banner mostra chi ha inviato`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implementare.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `fix: date di adozione, rifiuti e salvataggi atomici`.

### Task 10: Box, contabilità e documenti (B8)

**Files:**
- Modify:
  - `lib/features/boxes/box_logic.dart:153` e `edit_box_sheet.dart:117`: `String? boxDuplicato(List<Box> boxes, {required String settore, required int numero, String? escludiId})` restituisce il messaggio «Esiste già il box {settore} {numero}» oppure null. Confronto del settore case-insensitive e trimmato. Vale anche per la rinomina del settore (ogni box rinominato si controlla). Nuovi ID: `newEntityId('box', clock())`.
  - `lib/features/contabilita/documento_sheet.dart:91,110`: data di default = oggi, se nell'anno, altrimenti 31/12 dell'anno; picker con `firstDate` 1/1 e `lastDate` 31/12 dell'anno.
  - `lib/data/firestore/firestore_contabilita_repository.dart:111-131`: `generation` incrementata con `runTransaction`.
  - `lib/data/firestore/firestore_repositories.dart:608-616`: frammenti in più batch, ciascuno sotto i 9 MiB stimati sulla lunghezza base64.
  - `lib/features/contabilita/documento_page.dart:123` e `anno_page.dart:137`: future e stream memorizzati nello `State`; guardia `_esportando` sull'export.
- Test: `test/features/boxes/box_duplicate_test.dart`, `test/features/contabilita/documento_date_test.dart`, `test/data/document_chunks_test.dart`

- [ ] **Step 1: Test.**
  - `box duplicato rifiutato in creazione`.
  - `rinomina settore che crea duplicato rifiutata`.
  - `data documento dentro l'anno dell'archivio`.
  - `documento da 9 MB salvato in più batch`: si conta il numero di commit con `FakeFirebaseFirestore`, oppure si verifica la funzione pura di suddivisione `List<List<String>> chunkBatches(List<String> chunks, {int maxBytes = 9 * 1024 * 1024})`.
  - `export non parte due volte`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implementare.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `fix: box univoci, date contabili nell'anno, documenti grandi`.

### Task 11: Foto, filtri, CSV e date (B9)

**Files:**
- Modify:
  - `dog_gallery_page.dart:177,339-353,397-403`: conferma «Eliminare questa foto?»; catch generico → SnackBar.
  - `new_dog_wizard_page.dart:254-266` / `new_dog_submit.dart:85-176`: se le foto falliscono dopo la creazione, si cancella la bozza e si naviga alla galleria del cane creato con il messaggio «Cane salvato. Alcune foto non sono state caricate: riprova dalla galleria.»
  - `dog_list_query.dart:158-164`: con il filtro stato «Adottato» si includono gli archiviati.
  - `_vaccinoScaduto` (`:235-250`): usa `latestHealthPerDogAndType` (Task 8).
  - `lib/features/stats/stats_csv.dart`: separatore `;`, BOM `\uFEFF`.
  - `String csvSafe(String v)` in `lib/core/csv_safe.dart`: se `v` inizia con uno tra `= + - @ \t \r` restituisce `"'$v"`, poi si applica l'escaping delle virgolette. I microchip passano sempre da `"'$chip"`. Va usato sia in `csvEscape` sia in `contabilita_logic.dart:240`.
  - Giorni: `int giorniTra(DateTime a, DateTime b)` in `lib/core/date_days.dart`, calcolato su `DateTime.utc(y,m,d)`; sostituisce `difference(...).inDays` in `home_aggregators.dart:279,372,443`, `adoption_labels.dart:70`, `local_notification_plan.dart:268`, `notice_aggregators.dart:122,218`; `calendar_events.dart:98` e `notice_aggregators.dart:62` usano `DateTime(y,m,d+1)`.
- Test: `test/core/csv_safe_test.dart`, `test/core/date_days_test.dart`, test della galleria e dei filtri esistenti

- [ ] **Step 1: Test.**
  - `giorniTra 28/03→30/03 2027 = 2`, attraverso il cambio dell'ora legale.
  - `csvSafe('=HYPERLINK(1)') == "'=HYPERLINK(1)"`.
  - `csvSafe('-5')`: diventa `"'-5"`. Gli importi della contabilità vengono già formattati con la virgola decimale; si verifica che gli importi negativi restino leggibili, oppure si applica la neutralizzazione solo ai campi testuali, non agli importi.
  - `CSV statistiche inizia con BOM e usa ;`.
  - `filtro Adottato trova cani adottati archiviati`.
  - `elimina foto chiede conferma`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implementare.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `fix: conferme foto, filtri, CSV per Excel e giorni con ora legale`.

### Task 12: Minori (B11)

**Files:**
- Modify:
  - `parseItalianDate`: anno di esattamente 4 cifre.
  - `parseItalianDecimal`: rifiuta negativi, `NaN` e `Infinity`.
  - Validatori date di nascita, ingresso, stato e peso: «La data non può essere nel futuro».
  - `add_treatment_sheet.dart:236-256`: la modifica aggiorna la spesa collegata; la cancellazione della cura cancella la spesa collegata. Il collegamento è il campo già presente; se non c'è, si aggiunge l'opzionale `spesaId` sulla cura.
  - `dog_detail_page.dart:179-188` «Duplica»: azzera `box`, `stato` → `inRifugio`, `storicoStati`, `fotoCount`, `fotoCopertinaId`.
  - Controlli `mounted`: `edit_dog_page.dart:189-191`, `affido_page.dart:435-441`, `template_share.dart:60`.
  - `adoption_export.dart:157`: chiudere il dialogo con il suo context, non con il root navigator.
  - `router.dart:452`: `int.tryParse`, e redirect a `/contabilita` se è null.
  - `/debug/ui` registrata solo se `kDebugMode`.
  - `backend/firebase.json` hosting headers: `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: same-origin`. **Niente CSP** in questo task: con Flutter web e Firebase serve una verifica manuale; si annota come seguito.
  - `backend/scripts/replace_dogs_from_csv.mjs`: chiama l'export prima di cancellare e si interrompe se l'export fallisce.
  - `backend/tests/contabilita.rules.test.mjs:63`: legge `FIRESTORE_EMULATOR_HOST`.
- Test: estendere i test esistenti dei parser e dei validatori; `test/router_test.dart` per `/contabilita/abc/x`

- [ ] **Step 1: Test.**
  - `01/01/202 rifiutata`.
  - `-3 e Infinity rifiutati`.
  - `nascita domani rifiutata`.
  - `modifica costo cura aggiorna spesa`.
  - `duplica non copia box e foto`.
  - `/contabilita/abc/x non crasha`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Implementare.
- [ ] **Step 4:** PASS, anche `node --test` per gli script backend toccati.
- [ ] **Step 5:** Commit `fix: validazioni, cure-spese, duplica e piccoli crash`.

### Task 13: Regole Firestore più strette, compatibili con la 1.0.5 (B10)

**Files:**
- Modify: `backend/firestore.rules`, `backend/firestore.indexes.json`
- Test: `backend/tests/*.rules.test.mjs`

- [ ] **Step 1: Inventario.** Prima di scrivere le regole:
  - `grep -rn "collection('" lib | sed` per elencare le collezioni scritte dall'app;
  - confrontarle con `git show v1.0.5+51:lib` (o con il commit `696bb00`) per includere tutte quelle scritte dalla 1.0.5;
  - annotare le collezioni nel commento delle regole.
- [ ] **Step 2: Test.**
  - Profilo proprio:
    - `volontario aggiorna solo mustChangePassword/ultimoAccesso/coloreAvatar` → ok;
    - `volontario aggiunge un campo nuovo` → fail;
    - `volontario cambia createdAt` → fail.
  - Note:
    - `nota creata con autoreId di un altro da volontario` → fail;
    - `nota creata da referente con autoreId proprio` → ok;
    - `autore cambia autoreId` → fail.
    - Prima va verificato in `lib/features/dogs/…/add_note_sheet.dart` e nel codice del commit `696bb00` che la 1.0.5 usi sempre `autoreId = uid`. Se non è così, questi vincoli si omettono e la decisione si annota nel commit.
  - Review Focus 5, scritture tipiche della 1.0.5:
    - update del profilo proprio con i 3 campi;
    - creazione di una nota;
    - chunk di un documento del cane in `documents/{id}/chunks/{n}`;
    - tutte ok.
  - Frammenti: `chunk contabilita da referente senza validazione` → fail; deve passare dalla regola specifica.
  - Collezione inventata `xyz` → fail.
- [ ] **Step 3:** Eseguire i test sull'emulatore → FAIL.
- [ ] **Step 4:** Modificare le regole:
  - `{path=**}/chunks` → `match /documents/{docId}/chunks/{n}`;
  - il catch-all si sostituisce con un `match` esplicito per ogni collezione dell'inventario, con gli stessi permessi del catch-all attuale;
  - in `firestore.indexes.json` aggiungere `fieldOverrides` con `indexes: []` per i campi base64 delle collezioni `photos`, `photoFull` (o il nome reale), `chunks` e `g`, ricavati dal codice.
- [ ] **Step 5:** Test delle regole → PASS. `firebase deploy` **non** si esegue.
- [ ] **Step 6:** Commit `fix: regole Firestore più strette e compatibili con la 1.0.5`.

### Task 14: Versione e verifica dell'intero branch

**Files:** `pubspec.yaml` (`version: 1.0.6+52`, oppure il codice successivo a quello dell'ultima GitHub Release, letto con `gh release list -L 1`)

- [ ] **Step 1:** Aggiornare la versione.
- [ ] **Step 2:** Eseguire `flutter analyze`, `flutter test` e i test delle regole sull'emulatore → tutti verdi; annotare i numeri.
- [ ] **Step 3:** Simulazione di regressione con `FakeFirebaseFirestore`:
  - si caricano documenti nel formato 1.0.5 (presi dai fixture di test esistenti, con campi senza `tipo` e box con ID `a_1`);
  - si aprono con le schermate principali (lista cani, dettaglio, adozioni, box) in un test widget → nessuna eccezione.
- [ ] **Step 4:** `flutter build apk --release --split-per-abi` per verificare che compili. Non si pubblica.
- [ ] **Step 5:** Commit `release: versione 1.0.6+NN`.

### Task 15: Azioni esterne (solo con un sì esplicito dell'utente, una alla volta)

Ogni passo si propone in chat con cosa fa e cosa tocca, si aspetta il sì e poi si esegue.

1. Merge di `fix/audit-2026-12` in `main` (locale).
2. Backup di Firestore in sola lettura con `backend/scripts/export_firestore_json.mjs`, che dopo il Task 2 esclude `authTokens`. Il file resta in `backups/` (gitignored).
3. Pubblicazione della release con `tool/publish_test_release.ps1`.
4. `firebase deploy --only firestore:rules,firestore:indexes --project amici-per-la-coda`, poi un controllo manuale sul web di login, lista cani e nota.
5. Pulizia dei documenti di `authTokens` in produzione (script con `production_write_guard`) e dei vecchi `backups/*` che contengono token.
6. Pulizia della cronologia:
   - lavoro su un clone mirror: `git filter-repo --invert-paths` sui 5 percorsi del Task 1;
   - verifica che i tag `v*` esistano ancora;
   - `git push --force --all` e `--tags`.
   - Avvisare che i cloni esistenti vanno riclonati. Suggerire di chiedere a GitHub Support la rimozione delle viste in cache.
