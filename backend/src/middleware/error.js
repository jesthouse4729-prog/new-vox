'use strict';

const { validationResult } = require('express-validator');

/** Turns express-validator results into a 422 response. */
function validate(req, res, next) {
  const errors = validationResult(req);
  if (errors.isEmpty()) return next();
  return res.status(422).json({
    error: 'validation_failed',
    details: errors.array().map((e) => ({ field: e.path, message: e.msg })),
  });
}

/** Wrap async route handlers so rejections hit the error middleware. */
const asyncHandler = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

/** Central error responder — never leaks stack traces in production. */
function errorHandler(err, req, res, next) { // eslint-disable-line no-unused-vars
  const status = err.status || err.statusCode || 500;
  const payload = { error: err.code || 'server_error', message: err.message || 'Something went wrong' };
  if (err.name === 'CastError') payload.message = 'Invalid identifier';
  if (err.code === 11000) {
    payload.error = 'duplicate_key';
    payload.message = `${Object.keys(err.keyValue || {}).join(', ')} already in use`;
  }
  if (env_isDev()) console.error('[api]', err);
  res.status(status).json(payload);
}

function env_isDev() {
  return process.env.NODE_ENV !== 'production';
}

module.exports = { validate, asyncHandler, errorHandler };
