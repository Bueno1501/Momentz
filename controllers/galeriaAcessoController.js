const crypto = require("node:crypto");
const conexao = require("../config/db");

const consultarBanco = (sql, parametros = []) =>
    new Promise((resolve, reject) => {
        conexao.query(sql, parametros, (erro, resultado) => {
            if (erro) return reject(erro);
            resolve(resultado);
        });
    });

const tokenValido = (token) => {
    return typeof token === "string" &&
        /^[a-f0-9]{64}$/.test(token);
};

const gerarToken = () => {
    return crypto.randomBytes(32).toString("hex");
};

const gerarHash = (token) => {
    return crypto
        .createHash("sha256")
        .update(token)
        .digest("hex");
};


const buscarEventoGaleria = async (token) => {
    const sql = `
        SELECT
            evento_id,
            tipo_evento,
            descricao,
            data_evento,
            CASE
                WHEN data_evento IS NULL THEN 1
                WHEN DATE(
                    CONVERT_TZ(
                        UTC_TIMESTAMP(),
                        '+00:00',
                        '-03:00'
                    )
                ) > DATE_ADD(data_evento, INTERVAL 2 DAY)
                THEN 1
                ELSE 0
            END AS evento_encerrado
        FROM evento
        WHERE token_galeria = ?
        LIMIT 1
    `;

    const eventos = await consultarBanco(sql, [token]);

    return eventos[0] || null;
};

const validarTokenGaleria = async (req, res) => {
    const { token } = req.params;

    if (!tokenValido(token)) {
        return res.status(400).json({
            erro: "Token da galeria inválido."
        });
    }

    try {
        const evento = await buscarEventoGaleria(token);

        if (!evento) {
            return res.status(404).json({
                erro: "Galeria não encontrada."
            });
        }

        if (Number(evento.evento_encerrado) === 1) {
            return res.status(403).json({
                erro: "O prazo de acesso à galeria foi encerrado."
            });
        }

        delete evento.evento_encerrado;

        return res.status(200).json({
            mensagem: "Galeria disponível.",
            evento
        });

    } catch (erro) {
        console.error("Erro ao validar galeria:", erro.code);

        return res.status(500).json({
            erro: "Erro ao consultar a galeria."
        });
    }
};


const acessarGaleria = async (req, res) => {
    const { token } = req.params;
    const { nome, email } = req.body || {};

    if (!tokenValido(token)) {
        return res.status(400).json({
            erro: "Token da galeria inválido."
        });
    }

    if (
        typeof nome !== "string" ||
        typeof email !== "string"
    ) {
        return res.status(400).json({
            erro: "Informe o nome e o e-mail."
        });
    }

    const nomeLimpo = nome.trim();
    const emailLimpo = email.trim().toLowerCase();

    if (!nomeLimpo || nomeLimpo.length > 80) {
        return res.status(400).json({
            erro: "Informe um nome válido."
        });
    }

    if (
        emailLimpo.length > 100 ||
        !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(emailLimpo)
    ) {
        return res.status(400).json({
            erro: "Informe um e-mail válido."
        });
    }

    try {
        const evento = await buscarEventoGaleria(token);

        if (!evento) {
            return res.status(404).json({
                erro: "Galeria não encontrada."
            });
        }

        if (Number(evento.evento_encerrado) === 1) {
            return res.status(403).json({
                erro: "O prazo de acesso à galeria foi encerrado."
            });
        }


        const sqlCadastrar = `
            INSERT INTO galeria_usuario (
                evento_id,
                nome,
                email
            )
            VALUES (?, ?, ?)
            ON DUPLICATE KEY UPDATE
                galeria_usuario_id = galeria_usuario_id
        `;

        await consultarBanco(sqlCadastrar, [
            evento.evento_id,
            nomeLimpo,
            emailLimpo
        ]);


        const sqlUsuario = `
            SELECT
                galeria_usuario_id,
                evento_id,
                nome,
                email
            FROM galeria_usuario
            WHERE evento_id = ?
              AND email = ?
            LIMIT 1
        `;

        const usuarios = await consultarBanco(sqlUsuario, [
            evento.evento_id,
            emailLimpo
        ]);

        const usuario = usuarios[0];

        if (!usuario) {
            return res.status(500).json({
                erro: "Não foi possível identificar o usuário."
            });
        }


        const sqlParticipante = `
            SELECT participante_id
            FROM galeria_participante
            WHERE evento_id = ?
              AND email = ?
            LIMIT 1
        `;

        const participantes = await consultarBanco(
            sqlParticipante,
            [evento.evento_id, emailLimpo]
        );

        const participanteAutorizado =
            participantes.length > 0;


        const accessToken = gerarToken();
        const refreshToken = gerarToken();

        const accessTokenHash = gerarHash(accessToken);
        const refreshTokenHash = gerarHash(refreshToken);


        const sqlSessao = `
            INSERT INTO galeria_sessao (
                galeria_usuario_id,
                access_token_hash,
                refresh_token_hash,
                access_expira_em,
                refresh_expira_em
            )
            VALUES (
                ?, ?, ?,
                DATE_ADD(NOW(), INTERVAL 1 HOUR),
                DATE_ADD(NOW(), INTERVAL 30 DAY)
            )
        `;

        await consultarBanco(sqlSessao, [
            usuario.galeria_usuario_id,
            accessTokenHash,
            refreshTokenHash
        ]);

        res.set("Cache-Control", "no-store");

        return res.status(200).json({
            mensagem: "Acesso à galeria realizado com sucesso.",
            evento_id: evento.evento_id,
            galeria_usuario_id: usuario.galeria_usuario_id,
            nome: usuario.nome,
            email: usuario.email,
            participante_autorizado: participanteAutorizado,
            sessao: {
                access_token: accessToken,
                refresh_token: refreshToken,
                expires_in: 3600
            }
        });

    } catch (erro) {
        console.error("Erro ao acessar galeria:", erro.code);

        return res.status(500).json({
            erro: "Não foi possível acessar a galeria."
        });
    }
};


const renovarSessaoGaleria = async (req, res) => {

    const { refresh_token } = req.body || {};

    if (!tokenValido(refresh_token)) {
        return res.status(400).json({
            erro: "Refresh token inválido ou não informado."
        });
    }

    const refreshTokenHash = gerarHash(refresh_token);

    try {

        const sqlBuscar = `
            SELECT
                s.sessao_id,
                gu.galeria_usuario_id,
                gu.evento_id,

                CASE
                    WHEN e.data_evento IS NULL THEN 1

                    WHEN DATE(
                        CONVERT_TZ(
                            UTC_TIMESTAMP(),
                            '+00:00',
                            '-03:00'
                        )
                    ) > DATE_ADD(e.data_evento, INTERVAL 2 DAY)

                    THEN 1
                    ELSE 0
                END AS evento_encerrado

            FROM galeria_sessao s

            INNER JOIN galeria_usuario gu
                ON gu.galeria_usuario_id = s.galeria_usuario_id

            INNER JOIN evento e
                ON e.evento_id = gu.evento_id

            WHERE s.refresh_token_hash = ?
              AND s.refresh_expira_em > NOW()
              AND s.revogado_em IS NULL

            LIMIT 1
        `;

        const sessoes = await consultarBanco(
            sqlBuscar,
            [refreshTokenHash]
        );

        if (sessoes.length === 0) {
            return res.status(401).json({
                erro: "Sessão da galeria inválida ou expirada."
            });
        }

        const sessao = sessoes[0];

        if (Number(sessao.evento_encerrado) === 1) {
            return res.status(403).json({
                erro: "O prazo de acesso à galeria foi encerrado."
            });
        }


        const novoAccessToken = gerarToken();
        const novoRefreshToken = gerarToken();

        const novoAccessTokenHash = gerarHash(novoAccessToken);
        const novoRefreshTokenHash = gerarHash(novoRefreshToken);


        const sqlAtualizar = `
            UPDATE galeria_sessao s

            INNER JOIN galeria_usuario gu
                ON gu.galeria_usuario_id = s.galeria_usuario_id

            INNER JOIN evento e
                ON e.evento_id = gu.evento_id

            SET
                s.access_token_hash = ?,
                s.refresh_token_hash = ?,
                s.access_expira_em = DATE_ADD(
                    NOW(), INTERVAL 1 HOUR
                ),
                s.refresh_expira_em = DATE_ADD(
                    NOW(), INTERVAL 30 DAY
                )

            WHERE s.sessao_id = ?
              AND s.refresh_token_hash = ?
              AND s.refresh_expira_em > NOW()
              AND s.revogado_em IS NULL
              AND e.data_evento IS NOT NULL
              AND DATE(
                  CONVERT_TZ(
                      UTC_TIMESTAMP(),
                      '+00:00',
                      '-03:00'
                  )
              ) <= DATE_ADD(e.data_evento, INTERVAL 2 DAY)
        `;

        const resultado = await consultarBanco(
            sqlAtualizar,
            [
                novoAccessTokenHash,
                novoRefreshTokenHash,
                sessao.sessao_id,
                refreshTokenHash
            ]
        );

        if (resultado.affectedRows !== 1) {
            return res.status(401).json({
                erro: "Não foi possível renovar esta sessão."
            });
        }

        res.set("Cache-Control", "no-store");

        return res.status(200).json({
            mensagem: "Sessão da galeria renovada com sucesso.",

            evento_id: sessao.evento_id,
            galeria_usuario_id: sessao.galeria_usuario_id,

            sessao: {
                access_token: novoAccessToken,
                refresh_token: novoRefreshToken,
                expires_in: 3600
            }
        });

    } catch (erro) {

        console.error(
            "Erro ao renovar sessão da galeria:",
            erro.code
        );

        return res.status(500).json({
            erro: "Não foi possível renovar a sessão da galeria."
        });
    }
};

module.exports = {
    validarTokenGaleria,
    acessarGaleria,
    renovarSessaoGaleria
};