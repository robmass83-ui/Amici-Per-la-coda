import { spawnSync as realSpawnSync } from 'node:child_process';

/**
 * Esegue lo script di export (backup JSON) e lancia un errore se non riesce.
 * replace_dogs_from_csv.mjs lo chiama PRIMA di cancellare qualsiasi cosa: senza
 * un backup riuscito non si tocca nulla.
 */
export function runExportOrThrow({
  scriptPath,
  nodePath = process.execPath,
  env = process.env,
  spawnSync = realSpawnSync,
}) {
  const result = spawnSync(nodePath, [scriptPath], { env, stdio: 'inherit' });
  if (result.error) {
    throw new Error(
      `Export di backup non avviato (${result.error.message}): nessuna cancellazione eseguita.`,
    );
  }
  if (result.status !== 0) {
    throw new Error(
      `Export di backup fallito (codice ${result.status}): nessuna cancellazione eseguita.`,
    );
  }
}
