const express = require("express");

const router = express.Router();

const authAdminMiddleware = require(
  "../middlewares/authAdminMiddleware"
);

const {
  adicionarParticipante,
  listarParticipantes,
  removerParticipante,
} = require("../controllers/galeriaParticipantesController");

router.post(
  "/:eventoId",
  authAdminMiddleware,
  adicionarParticipante,
);

router.get(
  "/:eventoId",
  authAdminMiddleware,
  listarParticipantes,
);

router.delete(
  "/:eventoId/:participanteId",
  authAdminMiddleware,
  removerParticipante,
);

module.exports = router;