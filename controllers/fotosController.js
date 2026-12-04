const conexao = require("../config/db");
const crypto = require("crypto");

const {
  enviarArquivo,
  gerarUrlTemporaria,
  excluirArquivos,
} = require("../services/r2Service");

const consultarBanco = (sql, parametros = []) =>
  new Promise((resolve, reject) => {
    conexao.query(sql, parametros, (erro, resultado) => {
      if (erro) {
        return reject(erro);
      }

      resolve(resultado);
    });
  });

const buscarEventoAdministrador = async (usuarioId, eventoId) => {
  const sql = `
    SELECT evento_id
    FROM evento
    WHERE usuario_id = ?
      AND evento_id = ?
    LIMIT 1
  `;

  const resultados = await consultarBanco(sql, [usuarioId, eventoId]);

  return resultados[0]?.evento_id || null;
};

const validarArquivos = (arquivos, limite, res) => {
  if (!arquivos || arquivos.length === 0) {
    res.status(400).json({
      erro: "Selecione pelo menos uma foto.",
    });

    return false;
  }

  if (arquivos.length > limite) {
    res.status(400).json({
      erro: `Você pode enviar no máximo ${limite} fotos por vez.`,
    });

    return false;
  }

  return true;
};

const calcularValidadeGaleria = async (eventoId) => {
  const sql = `
    SELECT TIMESTAMPDIFF(
      SECOND,
      UTC_TIMESTAMP(),
      CONVERT_TZ(
        DATE_ADD(DATE(data_evento), INTERVAL 3 DAY),
        '-03:00',
        '+00:00'
      )
    ) AS segundos_restantes
    FROM evento
    WHERE evento_id = ?
    LIMIT 1
  `;

  const resultados = await consultarBanco(sql, [eventoId]);

  const segundos = Number(resultados[0]?.segundos_restantes || 0);

  return Math.max(0, Math.min(3600, segundos));
};

const prepararFotos = async (resultados, validade = 3600) => {
  return Promise.all(
    resultados.map(async (foto) => ({
      ...foto,
      url_foto: await gerarUrlTemporaria(foto.url_foto, validade),
    })),
  );
};

const validarAssinaturaImagem = (arquivo) => {
  const buffer = arquivo.buffer;

  if (!Buffer.isBuffer(buffer)) {
    return false;
  }

  switch (arquivo.mimetype) {
    case "image/jpeg":
      return (
        buffer.length >= 3 &&
        buffer[0] === 0xff &&
        buffer[1] === 0xd8 &&
        buffer[2] === 0xff
      );

    case "image/png":
      return (
        buffer.length >= 8 &&
        buffer
          .subarray(0, 8)
          .equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))
      );

    case "image/webp":
      return (
        buffer.length >= 12 &&
        buffer.toString("ascii", 0, 4) === "RIFF" &&
        buffer.toString("ascii", 8, 12) === "WEBP"
      );

    case "image/gif":
      return (
        buffer.length >= 6 &&
        (buffer.toString("ascii", 0, 6) === "GIF87a" ||
          buffer.toString("ascii", 0, 6) === "GIF89a")
      );

    default:
      return false;
  }
};

const salvarFotos = async (
  arquivos,
  eventoId,
  convidadoId,
  galeriaUsuarioId,
  res,
) => {
  const fotosSalvas = [];

  const extensoesPermitidas = {
    "image/jpeg": ".jpg",
    "image/png": ".png",
    "image/webp": ".webp",
    "image/gif": ".gif",
  };

  for (const arquivo of arquivos) {
    if (!extensoesPermitidas[arquivo.mimetype]) {
      return res.status(400).json({
        erro: "Formato de imagem não permitido.",
      });
    }

    if (!validarAssinaturaImagem(arquivo)) {
      return res.status(400).json({
        erro: "Arquivo de imagem inválido.",
      });
    }
  }

  for (const arquivo of arquivos) {
    const extensao = extensoesPermitidas[arquivo.mimetype];

    const nomeArquivo = `${crypto.randomUUID()}${extensao}`;

    const chave = `fotos/${eventoId}/${nomeArquivo}`;

    try {
      let validade = 3600;

      if (galeriaUsuarioId !== null) {
        validade = await calcularValidadeGaleria(eventoId);

        if (validade <= 0) {
          return res.status(403).json({
            erro: "O prazo de acesso à galeria foi encerrado.",
            fotos_salvas: fotosSalvas,
            quantidade_salva: fotosSalvas.length,
          });
        }
      }

      await enviarArquivo({
        chave,
        buffer: arquivo.buffer,
        tipoConteudo: arquivo.mimetype,
      });

      const sql = `
        INSERT INTO foto (
          url_foto,
          nome_arquivo,
          evento_id,
          convidado_id,
          galeria_usuario_id
        )
        VALUES (?, ?, ?, ?, ?)
      `;

      const resultado = await consultarBanco(sql, [
        chave,
        nomeArquivo,
        eventoId,
        convidadoId,
        galeriaUsuarioId,
      ]);

      let urlTemporaria = null;

      try {
        if (galeriaUsuarioId !== null) {
          validade = await calcularValidadeGaleria(eventoId);
        }

        if (validade > 0) {
          urlTemporaria = await gerarUrlTemporaria(chave, validade);
        }
      } catch (erroUrl) {
        console.error("Erro ao gerar URL temporária:", erroUrl);
      }

      fotosSalvas.push({
        foto_id: resultado.insertId,
        nome_arquivo: nomeArquivo,
        url_foto: urlTemporaria,
      });
    } catch (erro) {
      console.error("Erro ao salvar foto:", erro);

      return res.status(500).json({
        erro: "Ocorreu um erro durante o envio das fotos.",
        fotos_salvas: fotosSalvas,
        quantidade_salva: fotosSalvas.length,
      });
    }
  }

  return res.status(201).json({
    mensagem: "Fotos enviadas com sucesso!",
    quantidade: fotosSalvas.length,
    fotos: fotosSalvas,
  });
};

const uploadFotosConvidado = async (req, res) => {
  const arquivos = req.files;

  if (!validarArquivos(arquivos, 5, res)) {
    return;
  }

  const { evento_id, convidado_id } = req.convidado;

  return salvarFotos(arquivos, evento_id, convidado_id, null, res);
};

const uploadFotosGaleria = async (req, res) => {
  const arquivos = req.files;

  if (!validarArquivos(arquivos, 5, res)) {
    return;
  }

  const { evento_id, galeria_usuario_id } = req.galeria;

  return salvarFotos(arquivos, evento_id, null, galeria_usuario_id, res);
};

const uploadFotosAdministrador = async (req, res) => {
  const arquivos = req.files;

  if (!validarArquivos(arquivos, 20, res)) {
    return;
  }

  if (req.usuario.tipo_usuario !== "Administrador") {
    return res.status(403).json({
      erro: "Acesso permitido somente ao administrador.",
    });
  }

  const usuarioId = req.usuario.usuario_id;
  const { eventoId } = req.params;

  try {
    const eventoIdValidado = await buscarEventoAdministrador(
      usuarioId,
      eventoId,
    );

    if (!eventoIdValidado) {
      return res.status(403).json({
        erro: "Evento não encontrado ou não pertence ao administrador.",
      });
    }

    return salvarFotos(arquivos, eventoIdValidado, null, null, res);
  } catch (erro) {
    console.error("Erro ao validar evento:", erro);

    return res.status(500).json({
      erro: "Erro ao consultar evento.",
    });
  }
};

const listarFotosConvidado = async (req, res) => {
  const { evento_id, convidado_id } = req.convidado;

  try {
    const sql = `
            SELECT
                f.foto_id,
                f.nome_arquivo,
                f.url_foto,
                f.evento_id,
                f.convidado_id,
                f.galeria_usuario_id,
                COALESCE(
                    autor.nome,
                    gu.nome
                ) AS nome_convidado

            FROM foto f

            INNER JOIN convidado c
                ON c.convidado_id = ?
                AND c.evento_id = f.evento_id

            LEFT JOIN convidado autor
                ON autor.convidado_id = f.convidado_id
                AND autor.evento_id = f.evento_id

            LEFT JOIN galeria_usuario gu
                ON gu.galeria_usuario_id = f.galeria_usuario_id
                AND gu.evento_id = f.evento_id

            WHERE f.evento_id = ?

            AND (
                f.convidado_id = c.convidado_id

                OR BINARY gu.email =
                   BINARY LOWER(TRIM(c.email))

                OR EXISTS (
                    SELECT 1
                    FROM galeria_participante gp

                    WHERE gp.evento_id = f.evento_id

                    AND BINARY gp.email =
                        BINARY LOWER(TRIM(c.email))
                )
            )

            ORDER BY f.foto_id DESC
        `;

    const resultados = await consultarBanco(sql, [convidado_id, evento_id]);

    const fotos = await prepararFotos(resultados);

    res.set("Cache-Control", "no-store");

    return res.status(200).json(fotos);
  } catch (erro) {
    console.error("Erro ao buscar fotos do convidado:", erro);

    return res.status(500).json({
      erro: "Erro ao buscar suas fotos.",
    });
  }
};

const listarFotosGaleria = async (req, res) => {
  const { evento_id, galeria_usuario_id, email, participante_autorizado } =
    req.galeria;

  try {
    let sql = `
      SELECT
        f.foto_id,
        f.nome_arquivo,
        f.url_foto,
        f.evento_id,
        f.convidado_id,
        f.galeria_usuario_id,

        COALESCE(
          c.nome,
          gu.nome
        ) AS nome_convidado

      FROM foto f

      LEFT JOIN convidado c
        ON c.convidado_id = f.convidado_id
        AND c.evento_id = f.evento_id

      LEFT JOIN galeria_usuario gu
        ON gu.galeria_usuario_id =
           f.galeria_usuario_id
        AND gu.evento_id = f.evento_id

      WHERE f.evento_id = ?
    `;

    const parametros = [evento_id];

    if (!participante_autorizado) {
      sql += `
        AND (
          f.galeria_usuario_id = ?

          OR (
            f.convidado_id IS NOT NULL
            AND BINARY LOWER(TRIM(c.email)) =
                BINARY ?
          )
        )
      `;

      parametros.push(galeria_usuario_id, email);
    }

    sql += `
      ORDER BY f.foto_id DESC
    `;

    const resultados = await consultarBanco(sql, parametros);

    const validade = await calcularValidadeGaleria(evento_id);

    if (validade <= 0) {
      return res.status(403).json({
        erro: "O prazo de acesso à galeria foi encerrado.",
      });
    }

    const fotos = await prepararFotos(resultados, validade);

    res.set("Cache-Control", "no-store");

    return res.status(200).json(fotos);
  } catch (erro) {
    console.error("Erro ao listar fotos da galeria:", erro);

    return res.status(500).json({
      erro: "Erro ao buscar fotos da galeria.",
    });
  }
};

const listarFotosAdministrador = async (req, res) => {
  if (req.usuario.tipo_usuario !== "Administrador") {
    return res.status(403).json({
      erro: "Acesso permitido somente ao administrador.",
    });
  }

  const usuarioId = req.usuario.usuario_id;
  const { eventoId } = req.params;

  try {
    const eventoIdValido = await buscarEventoAdministrador(usuarioId, eventoId);

    if (!eventoIdValido) {
      return res.status(403).json({
        erro: "Evento não encontrado ou não pertence ao administrador.",
      });
    }

    const sql = `
      SELECT
        f.foto_id,
        f.nome_arquivo,
        f.url_foto,
        f.evento_id,
        f.convidado_id,
        f.galeria_usuario_id,

        COALESCE(
          c.nome,
          gu.nome
        ) AS nome_convidado

      FROM foto f

      LEFT JOIN convidado c
        ON c.convidado_id = f.convidado_id
        AND c.evento_id = f.evento_id

      LEFT JOIN galeria_usuario gu
        ON gu.galeria_usuario_id =
           f.galeria_usuario_id
        AND gu.evento_id = f.evento_id

      WHERE f.evento_id = ?

      ORDER BY f.foto_id DESC
    `;

    const resultados = await consultarBanco(sql, [eventoIdValido]);

    const fotos = await prepararFotos(resultados);

    return res.status(200).json(fotos);
  } catch (erro) {
    console.error("Erro ao listar fotos do evento:", erro);

    return res.status(500).json({
      erro: "Erro ao buscar fotos do evento.",
    });
  }
};

const excluirFotoAdministrador = async (req, res) => {
  if (req.usuario?.tipo_usuario !== "Administrador") {
    return res.status(403).json({
      erro: "Acesso permitido somente ao administrador.",
    });
  }

  const usuarioId = req.usuario.usuario_id;
  const eventoId = Number(req.params.eventoId);
  const fotoId = Number(req.params.fotoId);

  if (
    !Number.isSafeInteger(eventoId) ||
    eventoId <= 0 ||
    !Number.isSafeInteger(fotoId) ||
    fotoId <= 0
  ) {
    return res.status(400).json({
      erro: "Evento ou foto inválidos.",
    });
  }

  try {
    const sqlBuscar = `
            SELECT
                f.foto_id,
                f.url_foto,
                f.evento_id
            FROM foto f
            INNER JOIN evento e
                ON e.evento_id = f.evento_id
            WHERE f.foto_id = ?
              AND f.evento_id = ?
              AND e.usuario_id = ?
            LIMIT 1
        `;

    const fotos = await consultarBanco(sqlBuscar, [
      fotoId,
      eventoId,
      usuarioId,
    ]);

    if (fotos.length === 0) {
      return res.status(404).json({
        erro: "Foto não encontrada ou acesso não permitido.",
      });
    }

    const chave = fotos[0].url_foto;

    if (
      typeof chave !== "string" ||
      !chave.startsWith(`fotos/${eventoId}/`) ||
      chave.length <= `fotos/${eventoId}/`.length
    ) {
      return res.status(409).json({
        erro: "Arquivo da foto inválido.",
      });
    }

    await excluirArquivos(chave);

    const sqlExcluir = `
            DELETE f
            FROM foto f
            INNER JOIN evento e
                ON e.evento_id = f.evento_id
            WHERE f.foto_id = ?
              AND f.evento_id = ?
              AND e.usuario_id = ?
              AND f.url_foto = ?
        `;

    const resultado = await consultarBanco(sqlExcluir, [
      fotoId,
      eventoId,
      usuarioId,
      chave,
    ]);

    if (resultado.affectedRows === 0) {
      return res.status(409).json({
        erro: "Não foi possível finalizar a exclusão.",
      });
    }

    return res.status(200).json({
      mensagem: "Foto excluída com sucesso!",
      foto_id: fotoId,
    });
  } catch (erro) {
    console.error("Erro ao excluir foto:", erro);

    return res.status(500).json({
      erro: "Não foi possível excluir a foto.",
    });
  }
};

module.exports = {
  uploadFotosConvidado,
  uploadFotosAdministrador,
  uploadFotosGaleria,

  listarFotosConvidado,
  listarFotosAdministrador,
  listarFotosGaleria,
  excluirFotoAdministrador,
};
