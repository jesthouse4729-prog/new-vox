'use strict';

const router = require('express').Router();
const { body } = require('express-validator');
const ctrl = require('../controllers/roomController');
const { validate } = require('../middleware/error');
const { requireAuth } = require('../middleware/auth');

router.use(requireAuth);

router.get('/', ctrl.listRooms);

router.post(
  '/',
  [body('title').isLength({ min: 3, max: 60 }).withMessage('Title must be 3-60 characters')],
  validate,
  ctrl.createRoom
);

router.get('/:id', ctrl.getRoom);
router.get('/:id/messages', ctrl.getMessages);
router.patch('/:id', ctrl.updateRoom);
router.post('/:id/end', ctrl.endRoom);
router.delete('/:id/messages/:messageId', ctrl.deleteMessage);

module.exports = router;
