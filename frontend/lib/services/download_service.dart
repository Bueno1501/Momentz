import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;

class DownloadService {
  static Future<bool> baixarFoto({
    required String urlFoto,
    required String nomeArquivo,
  }) async {
    final uri = Uri.tryParse(urlFoto);

    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw Exception('Endereço da foto inválido.');
    }

    final nomeSeguro = nomeArquivo.trim().replaceAll(
      RegExp(r'[<>:"/\\|?*\x00-\x1F]'),
      '_',
    );

    if (nomeSeguro.isEmpty || nomeSeguro == '.' || nomeSeguro == '..') {
      throw Exception('Nome do arquivo inválido.');
    }

    final resposta = await http.get(uri).timeout(const Duration(seconds: 60));

    if (resposta.statusCode == 401 || resposta.statusCode == 403) {
      throw Exception(
        'Acesso indisponível. Atualize a galeria e tente novamente.',
      );
    }

    if (resposta.statusCode != 200) {
      throw Exception(
        'Não foi possível baixar a foto '
        '(${resposta.statusCode}).',
      );
    }

    final bytes = resposta.bodyBytes;

    if (bytes.isEmpty) {
      throw Exception('O arquivo recebido está vazio.');
    }

    final tipoConteudo = resposta.headers['content-type']
        ?.split(';')
        .first
        .trim()
        .toLowerCase();

    const tiposPermitidos = {
      'image/jpeg',
      'image/png',
      'image/webp',
      'image/gif',
    };

    if (!tiposPermitidos.contains(tipoConteudo)) {
      throw Exception('Formato de imagem inválido.');
    }

    final arquivo = await FilePicker.saveFile(
      dialogTitle: 'Baixar foto',
      fileName: nomeSeguro,
      bytes: bytes,
    );

    return arquivo != null;
  }
}
