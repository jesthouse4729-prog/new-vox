'use strict';

require('dotenv').config();

const env = {
  port: parseInt(process.env.PORT || '4000', 10),
  nodeEnv: process.env.NODE_ENV || 'development',
  clientUrl: process.env.CLIENT_URL || '*',

  mongoUri: process.env.MONGO_URI || 'mongodb://127.0.0.1:27017/voice_club',

  jwtSecret: process.env.JWT_SECRET || 'dev_secret_change_me',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '30d',

  agoraAppId: process.env.AGORA_APP_ID || '',
  agoraAppCertificate: process.env.AGORA_APP_CERTIFICATE || '',
  agoraCustomerKey: process.env.AGORA_CUSTOMER_KEY || '',
  agoraCustomerSecret: process.env.AGORA_CUSTOMER_SECRET || '',

  startingCoins: parseInt(process.env.STARTING_COINS || '10000', 10),
  withdrawMinimumPoints: parseInt(process.env.WITHDRAW_MINIMUM_POINTS || '10000', 10),
  coinsPerPoint: parseInt(process.env.COINS_PER_POINT || '100', 10),
};

module.exports = env;
