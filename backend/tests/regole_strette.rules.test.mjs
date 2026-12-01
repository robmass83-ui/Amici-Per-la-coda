// Task 13: regole più strette, compatibili con la 1.0.5 (commit 696bb00) e
// con il codice di questo ramo. Ogni scrittura "legittima" qui sotto riproduce
// quello che fa l'app: se una di queste fallisce, la regola è sbagliata.
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { after, before, test } from 'node:test';
import { fileURLToPath } from 'node:url';

const dir = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(join(dir, '..', 'firestore.rules'), 'utf8');
const at = new Date('2026-03-12T08:00:00Z');

function volunteer(ruolo, extra = {}) {
  return {
    nome: ruolo,
    cognome: 'Test',
    email: `${ruolo}@example.test`,
    ruolo,
    attivo: true,
    coloreAvatar: '#157A3C',
    mustChangePassword: true,
    createdAt: at,
    createdBy: 'vol-pres',
    updatedAt: at,
    updatedBy: 'vol-pres',
    ...extra,
  };
}

function nota(autoreId, extra = {}) {
  // Forma di Note.toMap() della 1.0.5 (= HEAD).
  return {
    dogId: 'fenice',
    tipo: 'generale',
    testo: 'Testo',
    autoreId,
    createdAt: at,
    ...extra,
  };
}

const contabile = {
  anno: 2026,
  nome: 'Fattura',
  data: at,
  tipologia: 'fattura',
  descrizione: '',
  mime: 'application/pdf',
  nomeFile: 'f.pdf',
  dimensione: 4,
  chunkCount: 1,
  generation: 1,
  createdAt: at,
  createdBy: 'vol-ref',
  updatedAt: at,
  updatedBy: 'vol-ref',
};

// Collezioni che prima passavano dal catch-all `{col}/{id}`.
const collezioniOperative = [
  'dogs',
  'health',
  'weights',
  'sponsorships',
  'expenses',
  'adopters',
  'vendors',
  'adoptions',
  'documents',
  'appointments',
  'boxes',
];

const [emulatorHost, emulatorPortRaw] = (
  process.env.FIRESTORE_EMULATOR_HOST || '127.0.0.1:8080'
).split(':');

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-amici-strette',
    firestore: { rules, host: emulatorHost, port: Number(emulatorPortRaw) },
  });
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await db.doc('volunteers/vol-pres').set(volunteer('presidente'));
    await db.doc('volunteers/vol-ref').set(volunteer('referente'));
    await db.doc('volunteers/vol-vol').set(volunteer('volontario'));
    await db.doc('dogs/fenice').set({
      nome: 'Fenice',
      pesoKg: 12,
      fotoCopertinaId: 'p1',
      fotoCount: 3,
    });
    await db.doc('notes/nota-vol').set(nota('vol-vol'));
    await db.doc('notes/nota-pres').set(nota('vol-pres'));
    const legacy = nota('x');
    delete legacy.autoreId;
    await db.doc('notes/nota-legacy').set(legacy);
    await db.doc('documents/doc-1').set({ dogId: 'fenice', chunkCount: 1 });
    await db.doc('documents/doc-1/chunks/0').set({ b64: 'QQ==', index: 0 });
    await db.doc('contabilita/c1').set(contabile);
    await db.doc('contabilita/c1/g/1/chunks/0').set({ index: 0, b64: 'QQ==' });
    await db.doc('xyz/1').set({ a: 1 });
    for (const col of collezioniOperative) {
      await db.doc(`${col}/esistente`).set({ dogId: 'fenice' });
    }
  });
});

after(async () => {
  await testEnv.cleanup();
});

const as = (uid) => testEnv.authenticatedContext(uid).firestore();

// ---------- Profilo proprio (volunteers) ----------

test('1.0.5 updateSelf: volontario aggiorna solo mustChangePassword/ultimoAccesso/coloreAvatar', async () => {
  const db = as('vol-vol');
  // Le tre chiamate reali della 1.0.5: una per campo, con update().
  await assertSucceeds(
    db.doc('volunteers/vol-vol').update({ ultimoAccesso: new Date() }),
  );
  await assertSucceeds(
    db.doc('volunteers/vol-vol').update({ mustChangePassword: false }),
  );
  await assertSucceeds(
    db.doc('volunteers/vol-vol').update({ coloreAvatar: '#E04552' }),
  );
  await assertSucceeds(
    db.doc('volunteers/vol-vol').update({
      mustChangePassword: false,
      ultimoAccesso: new Date(),
      coloreAvatar: '#2E7FD6',
    }),
  );
});

test('referente aggiorna il proprio ultimoAccesso', async () => {
  await assertSucceeds(
    as('vol-ref').doc('volunteers/vol-ref').update({ ultimoAccesso: new Date() }),
  );
});

test('volontario aggiunge un campo nuovo al proprio profilo → negato', async () => {
  const db = as('vol-vol');
  await assertFails(db.doc('volunteers/vol-vol').update({ telefono: '123' }));
  await assertFails(
    db.doc('volunteers/vol-vol').update({
      mustChangePassword: false,
      telefono: '123',
    }),
  );
});

test('volontario cambia createdAt/updatedAt del proprio profilo → negato', async () => {
  const db = as('vol-vol');
  await assertFails(db.doc('volunteers/vol-vol').update({ createdAt: new Date() }));
  await assertFails(db.doc('volunteers/vol-vol').update({ updatedAt: new Date() }));
});

test('volontario non aggiorna il profilo di un altro', async () => {
  await assertFails(
    as('vol-vol').doc('volunteers/vol-ref').update({ coloreAvatar: '#000000' }),
  );
});

test('presidente salva per intero un profilo (set) e il proprio', async () => {
  const db = as('vol-pres');
  await assertSucceeds(
    db.doc('volunteers/vol-ref').set(volunteer('referente', { attivo: true, updatedAt: new Date() })),
  );
  await assertSucceeds(
    db.doc('volunteers/vol-pres').update({ ultimoAccesso: new Date() }),
  );
});

// ---------- Note ----------

test('1.0.5 add_note_sheet: volontario crea una nota con autoreId = uid', async () => {
  await assertSucceeds(as('vol-vol').doc('notes/n_1').set(nota('vol-vol')));
});

test('nota creata con autoreId di un altro da volontario → negato', async () => {
  await assertFails(as('vol-vol').doc('notes/n_2').set(nota('vol-pres')));
});

test('nota creata da referente con autoreId proprio → ok', async () => {
  await assertSucceeds(as('vol-ref').doc('notes/n_3').set(nota('vol-ref')));
});

test('nota creata da referente con autoreId altrui → negato', async () => {
  await assertFails(as('vol-ref').doc('notes/n_4').set(nota('vol-vol')));
});

test('1.0.5 modifica nota (set con copyWith): autore e referente → ok', async () => {
  await assertSucceeds(
    as('vol-vol').doc('notes/nota-vol').set(nota('vol-vol', { testo: 'Nuovo' })),
  );
  await assertSucceeds(
    as('vol-ref').doc('notes/nota-vol').set(nota('vol-vol', { tipo: 'salute' })),
  );
});

test('autore cambia autoreId → negato (anche per il referente)', async () => {
  await assertFails(
    as('vol-vol').doc('notes/nota-vol').set(nota('vol-pres')),
  );
  await assertFails(
    as('vol-vol').doc('notes/nota-vol').update({ autoreId: 'vol-ref' }),
  );
  await assertFails(
    as('vol-ref').doc('notes/nota-pres').update({ autoreId: 'vol-ref' }),
  );
});

test('nota senza autoreId (vecchia): il referente la modifica con autoreId vuoto', async () => {
  // Note.fromMap → autoreId '' e copyWith lo riscrive così.
  await assertSucceeds(
    as('vol-ref').doc('notes/nota-legacy').set(nota('', { testo: 'Ok' })),
  );
});

test('volontario non modifica la nota altrui; il referente la cancella', async () => {
  await assertFails(
    as('vol-vol').doc('notes/nota-pres').set(nota('vol-pres', { testo: 'x' })),
  );
  await assertSucceeds(as('vol-ref').doc('notes/n_3').delete());
  await assertSucceeds(as('vol-vol').doc('notes/n_1').delete());
});

// ---------- Frammenti ----------

test('1.0.5 documento con chunk (batch unico) da referente → ok', async () => {
  const db = as('vol-ref');
  const batch = db.batch();
  batch.set(db.doc('documents/doc-105'), { dogId: 'fenice', chunkCount: 2 });
  batch.set(db.doc('documents/doc-105/chunks/0'), { b64: 'QQ==', index: 0 });
  batch.set(db.doc('documents/doc-105/chunks/1'), { b64: 'Qg==', index: 1 });
  await assertSucceeds(batch.commit());
  await assertSucceeds(db.doc('documents/doc-105/chunks/1').get());
  await assertSucceeds(db.doc('documents/doc-105/chunks/1').delete());
});

test('HEAD documento a più batch: padre solo nell\'ultimo → ok', async () => {
  const db = as('vol-ref');
  const b1 = db.batch();
  b1.set(db.doc('documents/doc-head/chunks/0'), { b64: 'QQ==', index: 0 });
  b1.set(db.doc('documents/doc-head/chunks/1'), { b64: 'QQ==', index: 1 });
  await assertSucceeds(b1.commit());
  const b2 = db.batch();
  b2.set(db.doc('documents/doc-head/chunks/2'), { b64: 'QQ==', index: 2 });
  b2.set(db.doc('documents/doc-head'), { dogId: 'fenice', chunkCount: 3 });
  await assertSucceeds(b2.commit());
});

test('chunk di documento: volontario legge ma non scrive', async () => {
  const db = as('vol-vol');
  await assertSucceeds(db.doc('documents/doc-1/chunks/0').get());
  await assertFails(
    db.doc('documents/doc-1/chunks/9').set({ b64: 'QQ==', index: 9 }),
  );
});

test('chunk contabilita da referente senza validazione → negato', async () => {
  const db = as('vol-ref');
  await assertFails(
    db.doc('contabilita/c1/g/2/chunks/0').set({
      index: 0,
      b64: 'QQ==',
      extra: true,
    }),
  );
  await assertFails(
    db.doc('contabilita/c1/g/2/chunks/1').set({ index: '1', b64: 'QQ==' }),
  );
});

test('chunk in una sottoraccolta non prevista → negato', async () => {
  await assertFails(
    as('vol-pres').doc('dogs/fenice/chunks/0').set({ b64: 'QQ==', index: 0 }),
  );
  await assertFails(
    as('vol-pres').doc('xyz/1/chunks/0').set({ b64: 'QQ==', index: 0 }),
  );
});

test('HEAD replaceFile contabile: transazione + residui + pulizia → ok', async () => {
  const db = as('vol-ref');
  // Residuo di un tentativo fallito sulla generazione 2.
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await context.firestore().doc('contabilita/c1/g/2/chunks/0').set({
      index: 0,
      b64: 'vecchio',
    });
  });
  const parent = db.doc('contabilita/c1');
  const base = await db.runTransaction(async (tx) => {
    const snap = await tx.get(parent);
    return snap.data().generation;
  });
  const batch = db.batch();
  batch.set(db.doc(`contabilita/c1/g/${base + 1}/chunks/0`), {
    index: 0,
    b64: 'QQ==',
  });
  batch.set(db.doc(`contabilita/c1/g/${base + 1}/chunks/1`), {
    index: 1,
    b64: 'Qg==',
  });
  await assertSucceeds(batch.commit());
  await assertSucceeds(
    db.runTransaction(async (tx) => {
      const snap = await tx.get(parent);
      if (snap.data().generation !== base) throw new Error('conflitto');
      tx.set(parent, {
        ...contabile,
        generation: base + 1,
        chunkCount: 2,
        dimensione: 2,
        updatedAt: new Date(),
      });
    }),
  );
  await assertSucceeds(db.doc(`contabilita/c1/g/${base}/chunks/0`).delete());
});

test('1.0.5 replaceFile contabile (set diretto del padre) → ok', async () => {
  const db = as('vol-ref');
  await assertSucceeds(
    db.doc('contabilita/c1/g/4/chunks/0').set({ index: 0, b64: 'QQ==' }),
  );
  await assertSucceeds(
    db.doc('contabilita/c1').set({ ...contabile, generation: 4 }),
  );
});

test('volontario crea un documento contabile con chunk validi → ok', async () => {
  const db = as('vol-vol');
  await assertSucceeds(
    db.doc('contabilita/c-vol/g/1/chunks/0').set({ index: 0, b64: 'QQ==' }),
  );
  await assertSucceeds(
    db.doc('contabilita/c-vol').set({ ...contabile, createdBy: 'vol-vol' }),
  );
});

// ---------- Collezioni dell'inventario ----------

for (const col of collezioniOperative) {
  test(`${col}: referente scrive, volontario legge ma non scrive`, async () => {
    const ref = as('vol-ref');
    await assertSucceeds(ref.doc(`${col}/nuovo`).set({ dogId: 'fenice' }));
    await assertSucceeds(ref.doc(`${col}/esistente`).update({ x: 1 }));
    await assertSucceeds(ref.doc(`${col}/nuovo`).delete());
    const vol = as('vol-vol');
    await assertSucceeds(vol.doc(`${col}/esistente`).get());
    await assertSucceeds(vol.collection(col).get());
    await assertFails(vol.doc(`${col}/altro`).set({ dogId: 'fenice' }));
  });
}

test('collezione inventata xyz → negata a tutti', async () => {
  const db = as('vol-pres');
  await assertFails(db.doc('xyz/1').get());
  await assertFails(db.collection('xyz').get());
  await assertFails(db.doc('xyz/2').set({ a: 1 }));
  await assertFails(db.doc('xyz/1').delete());
});

// ---------- Scritture di HEAD ----------

test('HEAD: box con ID box_<micro>_<suffisso> → ok', async () => {
  await assertSucceeds(
    as('vol-ref').doc('boxes/box_1733130000000000_ab12').set({
      nome: 'Box 7',
      createdAt: at,
    }),
  );
});

test('HEAD: save cane in merge senza pesoKg/fotoCopertinaId/fotoCount → ok', async () => {
  const db = as('vol-ref');
  await assertSucceeds(
    db.doc('dogs/fenice').set(
      { nome: 'Fenice', microchip: null, updatedAt: new Date() },
      { merge: true },
    ),
  );
  const snap = await db.doc('dogs/fenice').get();
  if (snap.data().pesoKg !== 12) throw new Error('pesoKg perso');
});

test('HEAD: saveAdoptionAndDog (batch adozione con tipo + cane in merge) → ok', async () => {
  const db = as('vol-ref');
  const batch = db.batch();
  batch.set(db.doc('adoptions/ad_1_x'), {
    dogId: 'fenice',
    stato: 'richiesta',
    tipo: 'affido',
    dataRichiesta: at,
  });
  batch.set(db.doc('dogs/fenice'), { stato: 'adottato' }, { merge: true });
  await assertSucceeds(batch.commit());
});

test('HEAD: scheda sanitaria con spesaId e peso con update del cane → ok', async () => {
  const db = as('vol-ref');
  await assertSucceeds(
    db.doc('health/h_1_x').set({ dogId: 'fenice', data: at, spesaId: 'e_1_x' }),
  );
  const batch = db.batch();
  batch.set(db.doc('weights/w_1_x'), { dogId: 'fenice', kg: 13, data: at });
  batch.update(db.doc('dogs/fenice'), {
    pesoKg: 13,
    updatedAt: new Date(),
    updatedBy: 'vol-ref',
  });
  await assertSucceeds(batch.commit());
});

test('collezioni personali e impostazioni restano come prima', async () => {
  const vol = as('vol-vol');
  await assertSucceeds(vol.doc('dogDrafts/vol-vol').set({ step: 1 }));
  await assertSucceeds(vol.doc('searchRecents/vol-vol').set({ q: ['fenice'] }));
  await assertFails(vol.doc('dogDrafts/vol-ref').set({ step: 1 }));
  await assertSucceeds(vol.doc('settings/association').get());
  await assertFails(vol.doc('settings/association').set({ a: 1 }));
  await assertSucceeds(as('vol-pres').doc('settings/association').set({ a: 1 }));
  await assertSucceeds(vol.collection('templates').get());
  await assertSucceeds(
    as('vol-ref').doc('templates/t1').set({ nome: 'Modulo', pdfB64: 'QQ==' }),
  );
  await assertFails(as('vol-ref').doc('templates/t1').set({ nome: 'Altro' }));
});
