# Correzioni dell'audit del 1° dicembre 2026

Data: 2026-12-01
Progetto: Amici per la Coda
Stato: opzioni consigliate scelte da Claude su delega esplicita dell'utente («seleziona tue consigliate»).
Fonte: report `D:\Amici per la coda\AUDIT-2026-12-01.md`, tenuto fuori dal repository perché cita file con dati personali.

## Perché

L'audit ha trovato tre categorie di problemi:
- dati personali pubblici su GitHub;
- un token di accesso per ogni volontario salvato in Firestore;
- bug che **sovrascrivono o cancellano dati** durante l'uso normale: cani, adozioni e documenti con ID duplicato; «Collega famiglia» che elimina richieste vere.

I volontari usano l'app ogni giorno su 3–4 telefoni Android (APK in sideload, aggiornamento in-app da GitHub Releases) e via web. L'obiettivo è correggere tutto **senza toccare i dati esistenti** e senza interrompere chi sta lavorando.

## Obiettivi

1. Nessun dato personale nel repository pubblico, né nella cronologia.
2. Nessun token di autenticazione salvato in Firestore.
3. Nessuna sovrascrittura o cancellazione involontaria (sezioni 3 e 4 dell'audit).
4. Correzione dei bug medi e minori dell'audit (sezioni 4 e 6) e delle regole Firestore (sezione 5) compatibili con la versione installata.
5. Una release `1.0.6` installabile sopra la `1.0.5+51` con l'aggiornamento in-app.

## Non obiettivi

- **Repo privato:** l'APK installato legge le Releases senza token (`GithubUpdateConfig.token` è vuoto in tutte le build). Rendendo il repo privato, i telefoni non riceverebbero più nessun aggiornamento, compreso questo. Il repo resta pubblico e ripulito.
- **Nuova chiave di firma:** Android rifiuterebbe l'aggiornamento su tutti i telefoni. Resta un rischio documentato, da affrontare in un progetto a parte con rotazione della chiave (APK Signature Scheme v3).
- **Cloud Functions, Storage o piano Blaze.**
- **Migrazioni dei dati in produzione:** il codice nuovo legge i documenti esistenti così come sono.
- **Rimozione degli indici composti inutilizzati:** il guadagno è minimo e c'è il rischio di sbagliare.
- **Verifica SHA-256 dell'APK negli aggiornamenti:** richiede di cambiare il formato della release (progetto a parte).
- **Paginazione lato server della lista cani:** vedi la sezione «Lasciato fuori» in fondo.

## Anti-obiettivi (fallimento anche se «funziona»)

- Un volontario con la 1.0.5 installata non riesce più a lavorare (login, inserimento cani, foto, note) dopo il deploy delle regole.
- Un documento esistente non si apre più, o perde campi alla prima modifica con la versione nuova.
- Un telefono non riesce ad aggiornarsi.
- Viene cancellato qualcosa in produzione senza un backup e senza un sì esplicito dell'utente.

## Vincoli

- **Compatibilità a due versioni:** per settimane coesisteranno 1.0.5 e 1.0.6.
  - Le regole devono accettare le scritture legittime della 1.0.5.
  - La 1.0.6 deve leggere documenti scritti dalla 1.0.5 e viceversa: campi nuovi solo opzionali, nessun campo rinominato.
- **Formato degli ID:** resta `prefisso_<micro>_<suffisso>`, perché esiste logica sui prefissi (`seed_ids.dart`, `seed_data.dart:156`). Gli ID esistenti non cambiano.
- **Testi e date:** in italiano, date `dd/MM/yyyy`, come nel resto dell'app.
- **Test:** ogni correzione ha almeno un test che fallisce prima e passa dopo. Restano verdi `flutter analyze`, `flutter test` e `npm run test:rules` (emulatore).
- **Nessun dato reale nei test:** solo `FakeFirebaseFirestore` ed emulatore `demo-*`.
- **Azioni esterne:** deploy delle regole, pulizia di `authTokens` in produzione, pubblicazione della release e force-push della cronologia si fanno solo a fine lavoro, una per una, dopo un sì esplicito dell'utente in chat.

## Approcci considerati (organizzazione del lavoro)

1. **Sessioni parallele, una per area** (privacy, bug dati, notifiche…) in worktree separati.
   Scartato:
   - la correzione dell'orologio tocca 55 punti in quasi tutte le feature;
   - `firestore_repositories.dart`, `dogs_providers.dart` e `local_notifications.dart` sono condivisi da più aree, quindi i merge sarebbero conflittuali;
   - la riscrittura della cronologia a fine lavoro invaliderebbe ogni branch ancora aperto.
2. **Una sessione, un branch (`fix/audit-2026-12`), blocchi sequenziali, un sotto-agente per blocco con revisione dopo ciascuno.** ← scelto. I blocchi vanno in ordine di gravità e in ordine di dipendenza (l'orologio prima di tutto ciò che usa «adesso»).
3. **Una release per blocco.** Scartato: più giri di aggiornamento sui telefoni, e i bug gravi restano in campo più a lungo. Si fa una release unica.

## Disegno per blocchi

### B1. Repository senza dati personali (locale; il push è separato)
- Smettere di tracciare questi file e aggiungerli a `.gitignore`, lasciandoli sul disco (servono agli script di import):
  - `docs/documenti-cani.zip`
  - `import/cani_facebook.csv`
  - `import/cani_rifugio.csv`
  - `import/foto_facebook.csv`
  - `backend/scripts/cani.csv`
- I test che li usano devono leggere fixture sintetiche in `test/` o `tool/import/fixtures/`.
- **Pulizia della cronologia:** `git filter-repo --invert-paths` sugli stessi percorsi, su un clone di backup, **dopo** il merge di tutti i blocchi. Poi force-push di branch e tag, previa conferma.
  - Le Releases restano legate ai nomi dei tag, quindi gli APK pubblicati non cambiano.
  - Va verificato su un clone che i tag `v*` puntino ancora a commit con lo stesso albero, salvo i file rimossi.
- Dopo il push: suggerire all'utente di chiedere a GitHub Support la rimozione delle viste in cache dei vecchi commit.

### B2. Niente più token in Firestore
- **App:**
  - rimuovere `_captureAndStoreRefreshToken`, `_rememberRefreshToken`, `saveAuthRefreshToken` e `getAuthRefreshToken`;
  - l'eliminazione di un volontario toglie il profilo, così l'account Auth resta senza accesso ai dati perché `attivo()` fallisce;
  - mostrare il messaggio: «Per eliminare anche l'accesso, rimuovi l'utente dalla console Firebase → Authentication.»
  - Il login non fa più il secondo sign-in REST.
- **Regole:** `match /authTokens/{id} { allow read, write: if false; }`. La 1.0.5 continua a scrivere, ma in un try/catch silenzioso (`volunteer_account_service.dart:368-372,388`): verificato che login e cambio password non si bloccano.
- **Script:** `export_firestore_json.mjs` esclude `authTokens`. Le cartelle `backups/` esistenti contengono token: dopo la conferma dell'utente si cancellano o si ripuliscono.
- **Produzione:** cancellare i documenti di `authTokens` (sono pochi), dopo il deploy delle regole e dopo un sì esplicito, con uno script che passa da `production_write_guard`.

### B3. Orologio e ID (bug più grave)
- **`dogListNowProvider`:** resta per compatibilità con i test e i provider di visualizzazione, ma deve **avanzare**.
  - Diventa un provider che si invalida a ogni ritorno in primo piano dell'app e a mezzanotte (timer).
  - Per **le scritture** (ID, `createdAt`/`updatedAt`, storico stati, date di default salvate) si usa un'ora presa **al momento del salvataggio**, tramite un `clockProvider` iniettabile: `DateTime Function()`, sovrascrivibile nei test.
- **`newEntityId(prefix, now, {index})`:** il formato diventa `${prefix}_${micros}_${index}${rand4}`, dove `rand4` sono 4 caratteri base36 casuali (`Random.secure`).
  - È compatibile con il controllo sul prefisso.
  - L'unicità non dipende più dall'orologio.
- **Test:** due creazioni con lo stesso `now` producono ID diversi; la simulazione dell'audit (due cani nella stessa sessione → due documenti) passa.

### B4. Bug di perdita dati
- **4a. Famiglia collegata.**
  - Un'adozione è un «legame famiglia» se ha `tipo == 'famiglia'` (nuovo campo opzionale, scritto da `familyLinkAdoption`). Per i documenti vecchi senza il campo vale la firma legacy: `storicoStati` vuoto, `referenteId` vuoto e questionario vuoto.
  - `replaceDogFamily` e «Scollega» cancellano **solo** i legami famiglia, mai le richieste vere.
  - «Scollega» chiede conferma prima di procedere.
  - Il campo nuovo deve sopravvivere a `Adoption.fromMap`/`toMap`.
- **4b. Export PDF di adozione:** i dati di salute e peso si leggono con `await repo.watchByDog(id).first`, come già si fa per le foto.
- **4c. Salvataggio del cane senza perdere dati altrui.**
  - I campi gestiti da altri flussi (`pesoKg`, `fotoCopertinaId`, `fotoCount`) non vengono riscritti da un `set()` completo di un `Dog` vecchio.
  - Il salvataggio del cane fa `set(..., SetOptions(merge: true))` **senza** quei tre campi, che restano scritti solo dai loro flussi (peso, foto).
  - Unica eccezione: la creazione, che li scrive con il valore iniziale.
- **4d. Peso attuale:** salvare un peso imposta `dogs.pesoKg` solo se è il più recente per data. La stessa logica esiste già in `delete`.

### B5. Sessione, login e logout
- **Stream globali:** quelli non-autoDispose (cani, copertine, volontari, modelli, home) dipendono da `signedInUserProvider`.
  - Al cambio utente si ricreano.
  - `SharedQuerySnapshots` riparte dopo un errore alla prossima sottoscrizione.
- **Gate dell'account:** si legge solo `volunteers/{uid}`.
  - Se il volontario non è attivo, o il documento manca o è illeggibile, si va su `AccountBlockedPage` con il messaggio.
  - `mustChangePassword` viene letto da quel documento.
- **Login:** si catturano tutti gli errori di `recordLogin` (il login resta valido) e `ultimoAccesso = adesso` è l'ora reale.
- **Logout:**
  - si cancellano le notifiche locali (`cancelAll`);
  - si fa `terminate()` + `clearPersistence()` di Firestore, in un try, e solo dopo che le scritture in coda sono state inviate (`waitForPendingWrites` con timeout). Se ci sono scritture non inviate, si avvisa l'utente prima di uscire, così non si perdono inserimenti offline.

### B6. Notifiche
- **`scheduleAll`:**
  - ogni `zonedSchedule` è in un try/catch;
  - le date passate si saltano;
  - se il permesso delle sveglie esatte manca, si usa `inexactAllowWhileIdle`.
- **Il piano parte da `clock()`, non da un «adesso» vecchio.**
- **Promemoria sanitari:**
  - si considera solo il record più recente per coppia cane + tipo;
  - si escludono i cani non presenti in rifugio (adottati, deceduti, in stallo fuori…), secondo gli stati del dominio.
  - Vale per home, notifiche e avvisi, con un'unica funzione condivisa.
- **ID delle notifiche:** sono stabili e senza collisioni, cioè assegnati in ordine dall'elenco ordinato, con base per tipo.

### B7. Adozioni e statistiche
- **Data di adozione:** è quella della voce di storico con `stato == adottato` ed `evento == null`, non dell'ultima voce.
- **Rifiuto di una richiesta:** rimette `adottabile = true` solo se il cane è ancora in rifugio.
- **Cambio di stato dell'adozione:**
  - adozione e cane si salvano in un unico `WriteBatch`;
  - qualsiasi errore viene mostrato all'utente.
- **Banner «modulo inviato da»:** usa l'`autoreId` della voce.

### B8. Box, contabilità e documenti
- **Box:**
  - si controlla che settore + numero sia unico, sia alla creazione sia alla modifica e alla rinomina del settore;
  - le nuove box hanno un ID univoco (`newEntityId('box', …)`);
  - le box esistenti mantengono il loro ID.
- **Contabilità:**
  - la data del documento parte da un giorno dell'anno dell'archivio ed è limitata a quell'anno;
  - `replaceFile` incrementa `generation` in una transazione.
- **Documenti grandi:** i frammenti si scrivono in più batch, sotto i 9 MiB ciascuno. In caso di errore il rollback è già previsto.
- **Pagina documento:** i byte vengono caricati una sola volta (future in `initState` o provider) e lo stream viene memorizzato. L'export ha una guardia contro il doppio tocco.

### B9. Foto, filtri, CSV e date
- **Foto:**
  - conferma prima di eliminare;
  - ogni errore di caricamento viene mostrato;
  - nel wizard, se una foto fallisce dopo la creazione del cane, si apre la galleria del cane già creato invece di ricrearlo.
- **Filtri:** «Adottato» include gli archiviati; «vaccino scaduto» considera solo l'ultimo record per tipo.
- **CSV delle statistiche:**
  - separatore `;` e BOM;
  - microchip esportati come testo (`="…"` è vietato perché è una formula: si usa il prefisso apostrofo);
  - neutralizzazione dei valori che iniziano con `= + - @ \t \r`, anche nel CSV della contabilità.
- **Calcolo dei giorni:** con `DateTime.utc(y,m,d)`. Per aggiungere giorni si usa `DateTime(y,m,d+n)`.

### B10. Regole Firestore (compatibili con la 1.0.5)
- **Profilo proprio:** l'auto-aggiornamento ammette solo `affectedKeys().hasOnly(['mustChangePassword','ultimoAccesso','coloreAvatar'])`. È verificato che `updateSelf` scrive solo questi campi.
- **Note:**
  - in creazione, `autoreId == request.auth.uid`, oppure chi scrive è presidente o referente;
  - nell'aggiornamento da parte dell'autore, `autoreId` non cambia.
  - Prima di applicarla va verificato in quali punti la 1.0.5 crea note e con quale `autoreId`. Se un flusso legittimo usa un altro autore, quel vincolo si omette.
- **Frammenti della contabilità:** la regola `{path=**}/chunks` si limita a `documents/{id}/chunks`.
- **Catch-all:** si sostituisce con l'elenco esplicito delle collezioni usate dall'app, ricavato dal codice. Ogni collezione scritta dalla 1.0.5 deve restare permessa.
- **Indici:** si aggiungono `fieldOverrides` che escludono dall'indicizzazione i campi base64 (`thumb`, `dati`, `b64` nelle collezioni interessate). È solo un risparmio di spazio, senza impatto sulle query, che sono tutte di uguaglianza su un solo campo.
- **Test:** nuovi casi in `backend/tests`. Il test della contabilità legge `FIRESTORE_EMULATOR_HOST`.

### B11. Minori
- **Validazione:**
  - no date future dove non hanno senso (nascita, ingresso, stato, peso);
  - l'anno deve avere 4 cifre;
  - niente numeri negativi o infiniti.
- **Cure:** modificare o cancellare una cura aggiorna o cancella la spesa collegata.
- **«Duplica cane»:** non copia box, stato, storico e conteggio foto.
- **Adottabilità:** «non ancora adottabile» si conserva. Se lo schema ha solo un booleano, si aggiunge un campo opzionale `adottabileNonAncora`; i lettori vecchi lo ignorano.
- **Controlli `mounted`** dove mancano.
- **Router:**
  - `int.tryParse` nelle rotte della contabilità;
  - `/debug/ui` registrato solo con `kDebugMode`.
- **Hosting web:** header `X-Frame-Options: DENY` e una CSP compatibile con Flutter web, verificata con l'emulatore hosting.
- **`replace_dogs_from_csv.mjs`:** fa un export di backup obbligatorio prima di cancellare.

## Ordine di rilascio (sicurezza dei dati)

1. Merge di tutti i blocchi su `main` locale, poi analyze, test e test delle regole tutti verdi.
2. **Backup:** l'export completo di Firestore viene fatto con lo script esistente in sola lettura, escludendo `authTokens`. Il file resta solo sul PC.
3. **Release `1.0.6`:** si pubblica con lo script esistente (`tool/publish_test_release.ps1`), previa conferma.
4. **Regole:** il deploy avviene dopo la release, previa conferma, perché sono compatibili con la 1.0.5. Subito dopo, verifica manuale sul web: login, lista cani, una nota.
5. **Pulizia di `authTokens` in produzione,** previa conferma.
6. **Pulizia della cronologia e force-push,** previa conferma.

## Decisioni prese dopo la revisione (scelte di Claude, su delega)

- **«Non ancora adottabile» fuori scope.** La 1.0.5 fa `set()` completo e cancellerebbe un campo nuovo. Inoltre `adottabile: false` oggi significa sia «No» sia «Non ancora» (il wizard salva `false`). Cambiarne il significato mentre convivono due versioni altererebbe lo stato dei cani esistenti. Si rimanda.
- **Promemoria sanitari (B6):**
  - si escludono i cani che `dogInArchivio()` considera archiviati e quelli negli stati `adottato`, `deceduto` e `trasferito`;
  - restano attivi per `inRifugio`, `inStallo` (anche con struttura di destinazione), `inCura`, `preaffido` e `restituito`;
  - meglio un promemoria in più che uno medico spento per errore.
- **Volontario eliminato e poi riaggiunto (B2):** se l'email è già in uso, l'errore spiega di rimuovere prima l'utente da Firebase console → Authentication. Non c'è alternativa senza Admin SDK.
- **Gate dell'account (B5):**
  - resta l'abbinamento attuale per email e UID, compresa la riparazione degli UID incrociati;
  - si aggiunge solo l'instradamento ad `AccountBlockedPage` quando il volontario non è attivo, o quando la lettura fallisce per permesso negato;
  - non cambia chi può entrare.
- **B4c:** `save()` per le modifiche fa un merge senza `pesoKg`, `fotoCopertinaId` e `fotoCount`. C'è un percorso `create()` separato per i cani nuovi. I null espliciti nel merge continuano a svuotare i campi svuotati dall'utente.
- **B8:** le box sono collegate ai cani per settore e numero, non per ID. Gli ID casuali per le nuove box sono quindi sicuri. Un telefono con la 1.0.5 può ancora creare duplicati: non si può impedire lato app.

## Lasciato al builder

- Il nome e la forma esatti di `clockProvider` e del meccanismo di refresh di `dogListNowProvider`.
- La struttura dei test.
- I testi esatti dei messaggi di conferma, in italiano e nello stile dell'app.

## Lasciato fuori, con motivo

- **Lettura di tutti i cani all'avvio (costo Spark):** con meno di 300 cani resta molto sotto le 50.000 letture al giorno. Cambiarla tocca la lista principale e aumenta il rischio. Si rimanda.
- **Token GitHub compilato nell'APK:** oggi è vuoto, quindi non c'è niente da esporre.
