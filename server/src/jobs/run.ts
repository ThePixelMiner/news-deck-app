// Entry point for Cloud Run jobs: `node dist/jobs/run.js gather|heat|edition`.
import { gather } from './gather.js';
import { heat } from './heat.js';
import { edition } from './edition.js';
import { pool } from '../lib/db.js';

const jobs = { gather, heat, edition } as const;
const name = process.argv[2] as keyof typeof jobs;

if (!jobs[name]) { console.error(`unknown job: ${name}`); process.exit(2); }
const started = Date.now();
jobs[name]()
  .then(r => console.log(JSON.stringify({ job: name, ms: Date.now() - started, ...r })))
  .catch(e => { console.error(e); process.exitCode = 1; })
  .finally(() => pool.end());
