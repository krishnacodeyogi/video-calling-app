const http = require('http');
const env = require('./config/env');
const logger = require('./utils/logger');
const connectDB = require('./config/db');
const createApp = require('./app');
const { attachSocketServer } = require('./socket/socketManager');
const fcm = require('./services/fcm.service');

async function bootstrap() {
  await connectDB();
  fcm.init();

  const app = createApp();
  const server = http.createServer(app);
  attachSocketServer(server, env.CLIENT_ORIGIN);

  server.listen(env.PORT, () => {
    logger.info(`HTTP + Socket.io listening on :${env.PORT} (${env.NODE_ENV})`);
  });

  const shutdown = (sig) => {
    logger.info(`Received ${sig}. Shutting down...`);
    server.close(() => process.exit(0));
    setTimeout(() => process.exit(1), 10000).unref();
  };
  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('unhandledRejection', (e) => logger.error(`unhandledRejection: ${e}`));
}

bootstrap();
