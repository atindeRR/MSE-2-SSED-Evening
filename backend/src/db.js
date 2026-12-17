import { readFile } from 'node:fs/promises';
import pg from 'pg';
import { config } from './config.js';

const { Pool } = pg;
export const pool = new Pool({ connectionString: config.databaseUrl });

// An idle socket may close during a PostgreSQL container replacement.
// pg discards it and opens a fresh connection on the next query.
pool.on('error', error => console.warn('Idle PostgreSQL connection closed:', error.code));

export async function waitForDatabase() {
  const schema = await readFile(new URL('../db/init.sql', import.meta.url), 'utf8');
  for (let attempt = 1; attempt <= 30; attempt++) {
    try {
      await pool.query(schema);
      console.log('PostgreSQL connection established');
      return;
    } catch (error) {
      console.log(`Waiting for PostgreSQL (${attempt}/30): ${error.message}`);
      await new Promise(resolve => setTimeout(resolve, 2000));
    }
  }
  throw new Error('Could not connect to PostgreSQL after 30 attempts');
}
