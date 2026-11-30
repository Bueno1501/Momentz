const conexao = require("../config/db");

const consultarBanco = (sql, parametros = []) =>
  new Promise((resolve, reject) => {
    conexao.query(sql, parametros, (erro, resultado) => {
      if (erro) {
        return reject(erro);
      }

      resolve(resultado);
    });
  });

const idValido = (id) =>
  Number.isSafeInteger(id) && id > 0;

const validarEventoAdministrador = async (usuarioId, eventoId) => {
  const sql = `
        SELECT evento_id
        FROM evento
        WHERE evento_id = ?
          AND usuario_id = ?
        LIMIT 1
    `;

  const eventos = await consultarBanco(sql, [
    eventoId,
    usuarioId,
  ]);

  return eventos.length > 0;
};


const adicionarParticipante = async (req, res) => {
  const usuarioId = req.usuario.usuario_id;
  const eventoId = Number(req.params.eventoId);

  const { email } = req.body || {};

  if (!idValido(eventoId)) {
    return res.status(400).json({
      erro: "Evento inválido.",
    });
  }

  if (typeof email !== "string") {
    return res.status(400).json({
      erro: "Informe o e-mail do participante.",
    });
  }

  const emailLimpo = email.trim().toLowerCase();

  if (
    emailLimpo.length > 100 ||
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(emailLimpo)
  ) {
    return res.status(400).json({
      erro: "Informe um e-mail válido.",
    });
  }

  try {
    const eventoValido = await validarEventoAdministrador(
      usuarioId,
      eventoId,
    );

    if (!eventoValido) {
      return res.status(403).json({
        erro: "Evento não encontrado ou acesso não autorizado.",
      });
    }

    const sql = `
            INSERT INTO galeria_participante (
                evento_id,
                email
            )
            VALUES (?, ?)
        `;

    const resultado = await consultarBanco(sql, [
      eventoId,
      emailLimpo,
    ]);

    return res.status(201).json({
      mensagem: "Participante autorizado com sucesso!",
      participante: {
        participante_id: resultado.insertId,
        evento_id: eventoId,
        email: emailLimpo,
      },
    });
  } catch (erro) {
    if (erro.code === "ER_DUP_ENTRY") {
      return res.status(409).json({
        erro: "Este participante já possui acesso à galeria.",
      });
    }

    console.error("Erro ao adicionar participante:", erro);

    return res.status(500).json({
      erro: "Erro ao adicionar participante.",
    });
  }
};

const listarParticipantes = async (req, res) => {
  const usuarioId = req.usuario.usuario_id;
  const eventoId = Number(req.params.eventoId);

  if (!idValido(eventoId)) {
    return res.status(400).json({
      erro: "Evento inválido.",
    });
  }

  try {
    const eventoValido = await validarEventoAdministrador(
      usuarioId,
      eventoId,
    );

    if (!eventoValido) {
      return res.status(403).json({
        erro: "Evento não encontrado ou acesso não autorizado.",
      });
    }

    const sql = `
            SELECT
                participante_id,
                evento_id,
                email,
                criado_em
            FROM galeria_participante
            WHERE evento_id = ?
            ORDER BY criado_em DESC, participante_id DESC
        `;

    const participantes = await consultarBanco(sql, [
      eventoId,
    ]);

    return res.status(200).json(participantes);
  } catch (erro) {
    console.error("Erro ao listar participantes:", erro);

    return res.status(500).json({
      erro: "Erro ao consultar participantes.",
    });
  }
};


const removerParticipante = async (req, res) => {
  const usuarioId = req.usuario.usuario_id;
  const eventoId = Number(req.params.eventoId);
  const participanteId = Number(req.params.participanteId);

  if (
    !idValido(eventoId) ||
    !idValido(participanteId)
  ) {
    return res.status(400).json({
      erro: "Identificadores inválidos.",
    });
  }

  try {
    const eventoValido = await validarEventoAdministrador(
      usuarioId,
      eventoId,
    );

    if (!eventoValido) {
      return res.status(403).json({
        erro: "Evento não encontrado ou acesso não autorizado.",
      });
    }

    const sql = `
            DELETE FROM galeria_participante
            WHERE participante_id = ?
              AND evento_id = ?
        `;

    const resultado = await consultarBanco(sql, [
      participanteId,
      eventoId,
    ]);

    if (resultado.affectedRows === 0) {
      return res.status(404).json({
        erro: "Participante não encontrado.",
      });
    }

    return res.status(200).json({
      mensagem: "Autorização removida com sucesso!",
    });
  } catch (erro) {
    console.error("Erro ao remover participante:", erro);

    return res.status(500).json({
      erro: "Erro ao remover participante.",
    });
  }
};

module.exports = {
  adicionarParticipante,
  listarParticipantes,
  removerParticipante,
};