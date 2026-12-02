const express = require("express");
const router = express.Router();

const {
  cadastrarFornecedor,
  listarFornecedoresEvento,
  editarFornecedor,
} = require("../controllers/fornecedoresController");

const authAdminMiddleware = require("../middlewares/authAdminMiddleware");

router.post("/", authAdminMiddleware, cadastrarFornecedor);

router.get("/evento/:eventoId", authAdminMiddleware, listarFornecedoresEvento);

router.put("/:fornecedorId", authAdminMiddleware, editarFornecedor);

module.exports = router;
