import { z } from 'zod';

const Env = z.object({
  DATABASE_URL: z.string(),
  GCP_PROJECT: z.string(),
  GCP_LOCATION: z.string().default('asia-south1'),
  WRITE_MODEL: z.string().default('gemini-2.5-flash'),
  EMBED_MODEL: z.string().default('text-embedding-005'),
  PORT: z.coerce.number().default(8080),
  PUSH_DAILY_CAP: z.coerce.number().default(3),
  QUIET_START_HOUR: z.coerce.number().default(22), // 10 PM IST
  QUIET_END_HOUR: z.coerce.number().default(7),    // 7 AM IST
  ELECTION_SILENCE: z.enum(['on', 'off']).default('off'),
});

export const config = Env.parse(process.env);
