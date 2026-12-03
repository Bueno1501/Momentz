
const express = require('express');
const router = express.Router();

const authMiddleware = require(
  '../middlewares/authMiddleware'
);

const authConvidadoMiddleware = require(
  '../middlewares/authConvidadoMiddleware'
);

const {
  criarCheckoutPresente,
  receberWebhookMercadoPago
} = require('../controllers/pagamentosController');

const {
  criarPagamentoPix,
  consultarStatusPix
} = require('../controllers/pagamentoPixController');

const {
  reconciliarPagamento
} = require('../controllers/reconciliacaoPagamentosController');


const {
    listarContribuicoes
} = require('../controllers/contribuicoesController');


router.post(
  '/checkout/presente',
  authConvidadoMiddleware,
  criarCheckoutPresente
);



router.post(
  '/pix',
  authConvidadoMiddleware,
  criarPagamentoPix
);



router.post(
  '/admin/reconciliar/:pagamentoId',
  authMiddleware,
  reconciliarPagamento
);

router.get(
  '/pix/:pagamentoId/status',
  authConvidadoMiddleware,
  consultarStatusPix
);

router.get(
    '/admin/:eventoId/presente/:presenteId/contribuicoes',
    authMiddleware,
    listarContribuicoes
);

router.post(
  '/webhook',
  receberWebhookMercadoPago
);

module.exports = router;
