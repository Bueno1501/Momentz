const express = require('express');
const multer = require('multer');

const router = express.Router();

const authMiddleware = require(
    '../middlewares/authMiddleware'
);

const authConvidadoMiddleware = require(
    '../middlewares/authConvidadoMiddleware'
);

const authGaleriaMiddleware = require(
    '../middlewares/authGaleriaMiddleware'
);

const authAdminMiddleware = require(
    '../middlewares/authAdminMiddleware'
);

const {
    uploadFotosConvidado,
    uploadFotosAdministrador,
    uploadFotosGaleria,

    listarFotosConvidado,
    listarFotosAdministrador,
    listarFotosGaleria,
    excluirFotoAdministrador
} = require('../controllers/fotosController');


const configurarUpload = (limiteFotos) => {
    return multer({
        storage: multer.memoryStorage(),

        limits: {
            fileSize: 10 * 1024 * 1024,
            files: limiteFotos
        },

        fileFilter: (req, file, cb) => {
            const tiposPermitidos = [
                'image/jpeg',
                'image/png',
                'image/webp',
                'image/gif'
            ];

            if (!tiposPermitidos.includes(file.mimetype)) {
                return cb(
                    new Error('Formato de imagem não permitido.')
                );
            }

            cb(null, true);
        }
    });
};

const uploadConvidado = configurarUpload(5);

const uploadGaleria = configurarUpload(5);

const uploadAdministrador = configurarUpload(20);


router.post(
    '/convidado/upload',
    authConvidadoMiddleware,
    uploadConvidado.array('fotos', 5),
    uploadFotosConvidado
);

router.get(
    '/convidado/minhas',
    authConvidadoMiddleware,
    listarFotosConvidado
);


router.post(
    '/galeria/upload',
    authGaleriaMiddleware,
    uploadGaleria.array('fotos', 5),
    uploadFotosGaleria
);

router.get(
    '/galeria/fotos',
    authGaleriaMiddleware,
    listarFotosGaleria
);


router.post(
    '/admin/:eventoId/upload',
    authMiddleware,
    uploadAdministrador.array('fotos', 20),
    uploadFotosAdministrador
);

router.get(
    '/admin/evento/:eventoId',
    authMiddleware,
    listarFotosAdministrador
);

router.delete(
    "/admin/:eventoId/:fotoId",
    authAdminMiddleware,
    excluirFotoAdministrador
);

module.exports = router;