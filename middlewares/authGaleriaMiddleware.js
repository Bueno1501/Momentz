const conexao = require("../config/db");
const crypto = require("node:crypto");

const authGaleriaMiddleware = (req, res, next) => {
  const authorization = req.headers.authorization;

  if (!authorization || !authorization.startsWith("Bearer ")) {
    return res.status(401).json({
      erro: "Token de acesso à galeria não informado.",
    });
  }

  const accessToken = authorization.substring(7);

  if (!/^[a-f0-9]{64}$/.test(accessToken)) {
    return res.status(401).json({
      erro: "Token de acesso à galeria inválido.",
    });
  }

  const accessTokenHash = crypto
    .createHash("sha256")
    .update(accessToken)
    .digest("hex");

  const sql = `
        SELECT
            s.sessao_id,
            gu.galeria_usuario_id,
            gu.evento_id,
            gu.nome,
            gu.email,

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
            END AS evento_encerrado,

            EXISTS (
                SELECT 1
                FROM galeria_participante gp
                WHERE gp.evento_id = gu.evento_id
                  AND gp.email = gu.email
            ) AS participante_autorizado

        FROM galeria_sessao s

        INNER JOIN galeria_usuario gu
            ON gu.galeria_usuario_id = s.galeria_usuario_id

        INNER JOIN evento e
            ON e.evento_id = gu.evento_id

        WHERE s.access_token_hash = ?
          AND s.access_expira_em > NOW()
          AND s.revogado_em IS NULL

        LIMIT 1
    `;

  conexao.query(sql, [accessTokenHash], (erro, sessoes) => {
    if (erro) {
      console.error("Erro ao autenticar acesso à galeria:", erro.code);

      return res.status(500).json({
        erro: "Erro ao verificar autenticação da galeria.",
      });
    }

    if (sessoes.length === 0) {
      return res.status(401).json({
        erro: "Sessão da galeria inválida ou expirada.",
      });
    }

    const sessao = sessoes[0];

    if (Number(sessao.evento_encerrado) === 1) {
      return res.status(403).json({
        erro: "O prazo de acesso à galeria foi encerrado.",
      });
    }

    req.galeria = {
      sessao_id: sessao.sessao_id,
      galeria_usuario_id: sessao.galeria_usuario_id,
      evento_id: sessao.evento_id,
      nome: sessao.nome,
      email: sessao.email,
      participante_autorizado: Number(sessao.participante_autorizado) === 1,
    };

    res.set("Cache-Control", "no-store");

    next();
  });
};

module.exports = authGaleriaMiddleware;
