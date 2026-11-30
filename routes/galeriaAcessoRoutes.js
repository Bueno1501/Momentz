const express = require("express");
const router = express.Router();

const authGaleriaMiddleware = require(
    "../middlewares/authGaleriaMiddleware"
);

const {
    validarTokenGaleria,
    acessarGaleria,
    renovarSessaoGaleria
} = require("../controllers/galeriaAcessoController");

router.get("/acesso/:token", validarTokenGaleria);


router.post("/acesso/:token", acessarGaleria);


router.post("/renovar-sessao", renovarSessaoGaleria);


router.get("/sessao", authGaleriaMiddleware, (req, res) => {
    return res.status(200).json({
        mensagem: "Sessão da galeria válida.",
        usuario: req.galeria
    });
});

module.exports = router;