import assert from 'node:assert/strict';
import { test } from 'node:test';
import { runExportOrThrow } from '../scripts/pre_replace_export.mjs';

test('export riuscito: non lancia e chiama lo script indicato', () => {
  const calls = [];
  runExportOrThrow({
    scriptPath: 'export.mjs',
    nodePath: 'node',
    env: {},
    spawnSync: (cmd, args) => {
      calls.push([cmd, args]);
      return { status: 0 };
    },
  });
  assert.deepEqual(calls, [['node', ['export.mjs']]]);
});

test('export con codice diverso da 0: abort', () => {
  assert.throws(
    () =>
      runExportOrThrow({
        scriptPath: 'export.mjs',
        spawnSync: () => ({ status: 2 }),
      }),
    /Export di backup fallito/,
  );
});

test('export non avviabile: abort', () => {
  assert.throws(
    () =>
      runExportOrThrow({
        scriptPath: 'export.mjs',
        spawnSync: () => ({ error: new Error('ENOENT'), status: null }),
      }),
    /non avviato/,
  );
});
