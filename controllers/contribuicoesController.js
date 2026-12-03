const conexao = require('../config/db');

const consultarBanco = (sql, parametros = []) => {
    return new Promise((resolve, reject) => {
        conexao.query(sql, parametros, (erro, resultado) => {
            if (erro) return reject(erro);
            resolve(resultado);
        });
    });
};


const listarContribuicoes = async (req, res) => {

    const administradorId = Number(req.usuario?.usuario_id);
    const eventoId = Number(req.params.eventoId);
    const presenteId = Number(req.params.presenteId);

    res.set('Cache-Control', 'no-store');

    if (
        !Number.isSafeInteger(administradorId) ||
        administradorId <= 0
    ) {
        return res.status(401).json({
            erro: 'Administrador não autenticado.'
        });
    }

    if (
        !Number.isSafeInteger(eventoId) ||
        eventoId <= 0 ||
        !Number.isSafeInteger(presenteId) ||
        presenteId <= 0
    ) {
        return res.status(400).json({
            erro: 'Identificador do evento ou presente inválido.'
        });
    }

    try {

        const registros = await consultarBanco(
            `
            SELECT
                p.presente_id,
                p.nome_presente,
                p.valor AS valor_presente,

                pg.pagamento_id,
                pg.valor_pagamento,
                pg.status_pagamento,
                pg.mensagem,
                pg.criado_em,

                COALESCE(
                    NULLIF(TRIM(c.nome), ''),
                    'Convidado não identificado'
                ) AS nome_convidado

            FROM presente p

            INNER JOIN evento e
                ON e.evento_id = p.evento_id

            LEFT JOIN pagamento pg
                ON pg.presente_id = p.presente_id
                AND pg.status_pagamento = 'APROVADO'
                AND pg.gateway_pagamento = 'MERCADO_PAGO'

            LEFT JOIN convidado c
                ON c.convidado_id = pg.convidado_id
                AND c.evento_id = p.evento_id

            WHERE p.presente_id = ?
                AND p.evento_id = ?
                AND e.usuario_id = ?
                AND p.tipo_presente = 'MOMENTZ'

            ORDER BY
                pg.criado_em DESC,
                pg.pagamento_id DESC
            `,
            [
                presenteId,
                eventoId,
                administradorId
            ]
        );


        if (registros.length === 0) {
            return res.status(404).json({
                erro: 'Presente não encontrado.'
            });
        }

        const presente = registros[0];

        const contribuicoes = registros
            .filter(registro => registro.pagamento_id !== null)
            .map(registro => ({
                pagamento_id: registro.pagamento_id,
                nome_convidado: registro.nome_convidado,
                valor_pagamento: Number(registro.valor_pagamento),
                status_pagamento: registro.status_pagamento,
                mensagem: registro.mensagem || '',
                criado_em: registro.criado_em
            }));


        const totalCentavos = contribuicoes.reduce(
            (total, contribuicao) => {
                return total + Math.round(
                    contribuicao.valor_pagamento * 100
                );
            },
            0
        );

        return res.status(200).json({
            presente_id: presente.presente_id,
            nome_presente: presente.nome_presente,
            valor_presente: Number(presente.valor_presente),
            quantidade_contribuicoes: contribuicoes.length,
            total_recebido: totalCentavos / 100,
            contribuicoes
        });

    } catch (erro) {

        console.error(
            'Erro ao listar contribuições:',
            erro.message
        );

        return res.status(500).json({
            erro: 'Não foi possível consultar as contribuições.'
        });
    }
};

module.exports = {
    listarContribuicoes
};