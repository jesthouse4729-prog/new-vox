'use strict';

const http = require('http');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const { Server } = require('socket.io');

const env = require('./src/config/env');
const { connectDB } = require('./src/config/db');
const routes = require('./src/routes');
const { errorHandler } = require('./src/middleware/error');
const { initSockets } = require('./src/sockets');

const app = express();

app.set('trust proxy', 1);
app.use(helmet());
app.use(cors({ origin: env.clientUrl === '*' ? true : env.clientUrl.split(','), credentials: true }));
app.use(express.json({ limit: '1mb' }));
if (env.nodeEnv !== 'test') app.use(morgan(env.nodeEnv === 'production' ? 'combined' : 'dev'));

app.use('/api', routes);

app.use((req, res) => res.status(404).json({ error: 'not_found', message: `No route for ${req.method} ${req.path}` }));
app.use(errorHandler);

const server = http.createServer(app);

const io = new Server(server, {
  cors: { origin: env.clientUrl === '*' ? true : env.clientUrl.split(','), methods: ['GET', 'POST'] },
  pingInterval: 20000,
  pingTimeout: 25000,
  maxHttpBufferSize: 5e5, // 500 KB — chat/gift payloads are tiny
});

initSockets(io);

async function bootstrap() {
  // Listen first so the API + socket.io come up immediately; the DB layer
  // retries on its own until Mongo is reachable.
  server.listen(env.port, () => {
    console.log('----------------------------------------------------');
    console.log(`  voice_club API  ::  http://localhost:${env.port}/api`);
    console.log(`  socket.io        ::  ws://localhost:${env.port}`);
    console.log(`  environment      ::  ${env.nodeEnv}`);
    console.log(`  agora mode       ::  ${env.agoraAppId ? 'configured' : 'NOT CONFIGURED (set AGORA_APP_ID)'}`);
    console.log('----------------------------------------------------');
  });

  await connectDB();
}

function shutdown(signal) {
  console.log(`\n[server] ${signal} received, shutting down...`);
  io.close();
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(1), 8000).unref();
}
['SIGINT', 'SIGTERM'].forEach((s) => process.on(s, () => shutdown(s)));

process.on('unhandledRejection', (reason) => console.error('[server] unhandledRejection:', reason));
process.on('uncaughtException', (err) => console.error('[server] uncaughtException:', err));

bootstrap().catch((err) => {
  console.error('[server] failed to start:', err);
  process.exit(1);
});

module.exports = { app, server, io };
