'use strict';

const { RtcTokenBuilder, RtcRole } = require('agora-access-token');
const env = require('../config/env');

/**
 * Short-lived (24h) Agora RTC token.
 * The Flutter client joins `channel` as `userId` with this token.
 */
function buildRtcToken({ channel, uid, role = 'publisher' }) {
  const appId = env.agoraAppId;
  const certificate = env.agoraAppCertificate;

  // No certificate => project is in "testing" mode, tokens are optional.
  if (!appId || !certificate) {
    return { token: null, appId, channel, uid, expiresAt: null, mode: 'testing' };
  }

  const agoraRole = role === 'subscriber' ? RtcRole.SUBSCRIBER : RtcRole.PUBLISHER;
  const privilegeExpire = Math.floor(Date.now() / 1000) + 60 * 60 * 24; // 24h

  const token = RtcTokenBuilder.buildTokenWithUserAccount(
    appId,
    certificate,
    channel,
    String(uid),
    agoraRole,
    privilegeExpire,
    privilegeExpire
  );

  return { token, appId, channel, uid, expiresAt: privilegeExpire, mode: 'production' };
}

/**
 * Pub/sub roles are derived from the seat:
 *  - seated (host/speaker/moderator) => publisher (mic)
 *  - audience                        => subscriber (listen only)
 */
function tokenForSeat({ channel, uid, isSeated }) {
  return buildRtcToken({ channel, uid, role: isSeated ? 'publisher' : 'subscriber' });
}

module.exports = { buildRtcToken, tokenForSeat };
