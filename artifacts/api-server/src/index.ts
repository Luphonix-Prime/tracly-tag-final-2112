import path from "path";
import * as dotenv from "dotenv";

// Load .env from workspace root or current working directory before other imports read process.env
dotenv.config({ path: path.resolve(process.cwd(), ".env") });
dotenv.config({ path: path.resolve(process.cwd(), "../../.env") });

import app from './app.js';
import { logger } from './lib/logger.js';
import { bootstrapDatabase } from './lib/bootstrap.js';
import { verifySmtpStartup } from './lib/mail.js';

const rawPort = process.env["PORT"] || "3000";

const port = Number(rawPort);

if (Number.isNaN(port) || port <= 0) {
  throw new Error(`Invalid PORT value: "${rawPort}"`);
}

async function start() {
  await bootstrapDatabase();
  await verifySmtpStartup();

  app.listen(port, (err) => {
    if (err) {
      logger.error({ err }, "Error listening on port");
      process.exit(1);
    }

    logger.info({ port }, "Server listening");
  });
}

start().catch((err) => {
  logger.error({ err }, "Startup failure");
  process.exit(1);
});
