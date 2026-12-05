const { Router } = require('express');
const { body } = require('express-validator');
const { requireAuth, requireRole } = require('../middleware/auth');
const { validate } = require('../middleware/errorHandler');
const { ROLES } = require('../config/constants');
const c = require('../controllers/payments.controller');

const router = Router();

router.post(
  '/init',
  requireAuth,
  requireRole(ROLES.STUDENT),
  body('commandeId').isString().trim().notEmpty().withMessage('La commande est obligatoire.'),
  validate,
  c.initier,
);


// Route de vérification d'un paiement par sa référence (pas de jeton) : la sécurité vient de la revérification auprès de DHMAD
router.get('/webhook', c.webhook);

module.exports = router;
