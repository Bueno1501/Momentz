const conexao = require("../config/db");

const verificarEventoAdministrador = (usuarioId, eventoId, callback) => {
  const sql = `
        SELECT evento_id
        FROM evento
        WHERE evento_id = ?
          AND usuario_id = ?
        LIMIT 1
    `;

  conexao.query(sql, [eventoId, usuarioId], (erro, resultados) => {
    if (erro) {
      return callback(erro);
    }

    callback(null, resultados.length > 0 ? resultados[0].evento_id : null);
  });
};

const cadastrarFornecedor = (req, res) => {
  if (req.usuario.tipo_usuario !== "Administrador") {
    return res.status(403).json({
      erro: "Acesso permitido somente ao administrador.",
    });
  }

  const {
    nome,
    categoria,
    telefone,
    email,
    valor,
    observacao,
    status_fornecedor,
    evento_id,
  } = req.body;

  if (!evento_id) {
    return res.status(400).json({
      erro: "O evento não foi informado.",
    });
  }

  verificarEventoAdministrador(
    req.usuario.usuario_id,
    evento_id,
    (erro, eventoValidado) => {
      if (erro) {
        console.error(erro);

        return res.status(500).json({
          erro: "Erro ao validar evento.",
        });
      }

      if (!eventoValidado) {
        return res.status(403).json({
          erro: "Evento não encontrado ou não pertence ao administrador.",
        });
      }

      const sql = `
                INSERT INTO fornecedor (
                    nome,
                    categoria,
                    telefone,
                    email,
                    valor,
                    observacao,
                    status_fornecedor,
                    evento_id
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            `;

      conexao.query(
        sql,
        [
          nome,
          categoria,
          telefone,
          email,
          valor,
          observacao,
          status_fornecedor,
          eventoValidado,
        ],
        (erro, resultado) => {
          if (erro) {
            console.error(erro);

            return res.status(500).json({
              erro: "Erro ao cadastrar fornecedor.",
            });
          }

          return res.status(201).json({
            mensagem: "Fornecedor cadastrado com sucesso!",
            fornecedor_id: resultado.insertId,
          });
        },
      );
    },
  );
};

const listarFornecedoresEvento = (req, res) => {
  if (req.usuario.tipo_usuario !== "Administrador") {
    return res.status(403).json({
      erro: "Acesso permitido somente ao administrador.",
    });
  }

  const { eventoId } = req.params;
  const usuarioId = req.usuario.usuario_id;

  verificarEventoAdministrador(usuarioId, eventoId, (erro, eventoValidado) => {
    if (erro) {
      console.error(erro);

      return res.status(500).json({
        erro: "Erro ao validar evento.",
      });
    }

    if (!eventoValidado) {
      return res.status(403).json({
        erro: "Evento não encontrado ou não pertence ao administrador.",
      });
    }

    const sql = `
                SELECT *
                FROM fornecedor
                WHERE evento_id = ?
                ORDER BY nome
            `;

    conexao.query(sql, [eventoValidado], (erro, resultado) => {
      if (erro) {
        console.error(erro);

        return res.status(500).json({
          erro: "Erro ao listar fornecedores.",
        });
      }

      return res.status(200).json(resultado);
    });
  });
};

const editarFornecedor = (req, res) => {
  if (req.usuario.tipo_usuario !== "Administrador") {
    return res.status(403).json({
      erro: "Acesso permitido somente ao administrador.",
    });
  }

  const fornecedorId = Number(req.params.fornecedorId);
  const usuarioId = req.usuario.usuario_id;

  const { nome, categoria, telefone, email, valor, observacao, evento_id } =
    req.body || {};

  const eventoId = Number(evento_id);

  if (
    !Number.isSafeInteger(fornecedorId) ||
    fornecedorId <= 0 ||
    !Number.isSafeInteger(eventoId) ||
    eventoId <= 0
  ) {
    return res.status(400).json({
      erro: "Fornecedor ou evento inválido.",
    });
  }

  if (
    typeof nome !== "string" ||
    !nome.trim() ||
    typeof categoria !== "string" ||
    !categoria.trim() ||
    typeof telefone !== "string" ||
    !telefone.trim() ||
    typeof email !== "string" ||
    !email.trim()
  ) {
    return res.status(400).json({
      erro: "Preencha todos os campos obrigatórios.",
    });
  }

  const telefoneLimpo = telefone.replace(/\D/g, "");

  if (telefoneLimpo.length !== 11) {
    return res.status(400).json({
      erro: "Informe um telefone válido.",
    });
  }

  const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

  if (!emailRegex.test(email.trim())) {
    return res.status(400).json({
      erro: "Informe um e-mail válido.",
    });
  }

  if (
    typeof valor !== "number" ||
    !Number.isFinite(valor) ||
    valor < 0 ||
    !/^\d+(\.\d{1,2})?$/.test(String(valor))
  ) {
    return res.status(400).json({
      erro: "Informe um valor válido.",
    });
  }

  if (
    observacao !== undefined &&
    observacao !== null &&
    typeof observacao !== "string"
  ) {
    return res.status(400).json({
      erro: "Observação inválida.",
    });
  }

  verificarEventoAdministrador(usuarioId, eventoId, (erro, eventoValidado) => {
    if (erro) {
      console.error(erro);

      return res.status(500).json({
        erro: "Erro ao validar evento.",
      });
    }

    if (!eventoValidado) {
      return res.status(403).json({
        erro: "Evento não encontrado ou não pertence ao administrador.",
      });
    }

    const sql = `
        UPDATE fornecedor AS f
        INNER JOIN evento AS e
          ON f.evento_id = e.evento_id
        SET
          f.nome = ?,
          f.categoria = ?,
          f.telefone = ?,
          f.email = ?,
          f.valor = ?,
          f.observacao = ?
        WHERE f.fornecedor_id = ?
          AND f.evento_id = ?
          AND e.usuario_id = ?
      `;

    conexao.query(
      sql,
      [
        nome.trim(),
        categoria.trim(),
        telefone.trim(),
        email.trim().toLowerCase(),
        valor,
        observacao?.trim() ?? "",
        fornecedorId,
        eventoValidado,
        usuarioId,
      ],
      (erro, resultado) => {
        if (erro) {
          console.error(erro);

          return res.status(500).json({
            erro: "Erro ao atualizar fornecedor.",
          });
        }

        if (resultado.affectedRows === 0) {
          return res.status(404).json({
            erro: "Fornecedor não encontrado no evento ou nenhuma linha correspondente foi atualizada.",
          });
        }

        return res.status(200).json({
          mensagem: "Fornecedor atualizado com sucesso!",
          fornecedor_id: fornecedorId,
        });
      },
    );
  });
};

const excluirFornecedor = (req, res) => {
  if (req.usuario.tipo_usuario !== "Administrador") {
    return res.status(403).json({
      erro: "Acesso permitido somente ao administrador.",
    });
  }

  const fornecedorId = Number(req.params.fornecedorId);
  const eventoId = Number(req.params.eventoId);
  const usuarioId = req.usuario.usuario_id;

  if (
    !Number.isSafeInteger(fornecedorId) ||
    fornecedorId <= 0 ||
    !Number.isSafeInteger(eventoId) ||
    eventoId <= 0
  ) {
    return res.status(400).json({
      erro: "Fornecedor ou evento inválido.",
    });
  }

  verificarEventoAdministrador(usuarioId, eventoId, (erro, eventoValidado) => {
    if (erro) {
      console.error(erro);

      return res.status(500).json({
        erro: "Erro ao validar evento.",
      });
    }

    if (!eventoValidado) {
      return res.status(403).json({
        erro: "Evento não encontrado ou não pertence ao administrador.",
      });
    }

    const sql = `
        DELETE f
        FROM fornecedor AS f
        INNER JOIN evento AS e
          ON f.evento_id = e.evento_id
        WHERE f.fornecedor_id = ?
          AND f.evento_id = ?
          AND e.usuario_id = ?
      `;

    conexao.query(
      sql,
      [fornecedorId, eventoValidado, usuarioId],
      (erro, resultado) => {
        if (erro) {
          console.error(erro);

          if (erro.code === "ER_ROW_IS_REFERENCED_2") {
            return res.status(409).json({
              erro: "O fornecedor possui registros vinculados.",
            });
          }

          return res.status(500).json({
            erro: "Erro ao excluir fornecedor.",
          });
        }

        if (resultado.affectedRows === 0) {
          return res.status(404).json({
            erro: "Fornecedor não encontrado neste evento.",
          });
        }

        return res.status(200).json({
          mensagem: "Fornecedor excluído com sucesso!",
          fornecedor_id: fornecedorId,
        });
      },
    );
  });
};

module.exports = {
  cadastrarFornecedor,
  listarFornecedoresEvento,
  editarFornecedor,
  excluirFornecedor,
};
