import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ApiService {
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://momentz-production.up.railway.app',
  );
  static String? token;

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static const String _guestAccessKey = 'guest_access_token';
  static const String _guestRefreshKey = 'guest_refresh_token';
  static const String _guestIdKey = 'guest_id';
  static const String _guestEventIdKey = 'guest_event_id';
  static const String _guestEmailKey = 'guest_email';
  static const String _galeriaSessaoKey = 'galeria_sessao';

  static Future<String?>? _renovacaoGaleriaEmAndamento;

  static MediaType? _tipoImagem(String nomeArquivo) {
    final extensao = nomeArquivo.split('.').last.toLowerCase();

    switch (extensao) {
      case 'jpg':
      case 'jpeg':
        return MediaType('image', 'jpeg');
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      case 'gif':
        return MediaType('image', 'gif');
      case 'heic':
        return MediaType('image', 'heic');
      case 'heif':
        return MediaType('image', 'heif');
      case 'avif':
        return MediaType('image', 'avif');
      default:
        return null;
    }
  }

  // ============================================================
  // FORNECEDORES
  // ============================================================

  static Future cadastrarFornecedor({
    required String nome,
    required String categoria,
    required String telefone,
    required String email,
    required double valor,
    required String observacao,
    required String statusFornecedor,
    required int eventoId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/fornecedores'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'nome': nome,
        'categoria': categoria,
        'telefone': telefone,
        'email': email,
        'valor': valor,
        'observacao': observacao,
        'status_fornecedor': statusFornecedor,
        'evento_id': eventoId,
      }),
    );

    final dados = jsonDecode(response.body);

    if (response.statusCode == 201) {
      return dados;
    }

    throw Exception(dados['erro'] ?? 'Erro ao cadastrar fornecedor.');
  }

  static Future<List<dynamic>> buscarFornecedores(int eventoId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/fornecedores/evento/$eventoId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final dados = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return List<dynamic>.from(dados);
    }

    throw Exception(dados['erro'] ?? 'Erro ao buscar fornecedores.');
  }

  static Future<Map<String, dynamic>> editarFornecedor({
    required int fornecedorId,
    required int eventoId,
    required String nome,
    required String categoria,
    required String telefone,
    required String email,
    required double valor,
    required String observacao,
  }) async {
    final tokenAdmin = token;

    if (tokenAdmin == null || tokenAdmin.isEmpty) {
      throw Exception('Administrador não autenticado.');
    }

    final response = await http
        .put(
          Uri.parse('$baseUrl/fornecedores/$fornecedorId'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $tokenAdmin',
          },
          body: jsonEncode({
            'evento_id': eventoId,
            'nome': nome.trim(),
            'categoria': categoria.trim(),
            'telefone': telefone.trim(),
            'email': email.trim().toLowerCase(),
            'valor': valor,
            'observacao': observacao.trim(),
          }),
        )
        .timeout(const Duration(seconds: 25));

    dynamic dados;

    try {
      dados = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw Exception('Resposta inválida do servidor.');
    }

    if (dados is! Map<String, dynamic>) {
      throw Exception('Formato de resposta inválido.');
    }

    if (response.statusCode != 200) {
      throw Exception(dados['erro'] ?? 'Erro ao atualizar fornecedor.');
    }

    return dados;
  }

  static Future<Map<String, dynamic>> excluirFornecedor({
    required int fornecedorId,
    required int eventoId,
  }) async {
    final tokenAdmin = token;

    if (tokenAdmin == null || tokenAdmin.isEmpty) {
      throw Exception('Administrador não autenticado.');
    }

    final response = await http
        .delete(
          Uri.parse('$baseUrl/fornecedores/evento/$eventoId/$fornecedorId'),
          headers: {
            'Authorization': 'Bearer $tokenAdmin',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 25));

    dynamic dados;

    try {
      dados = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw Exception('Resposta inválida do servidor.');
    }

    if (dados is! Map<String, dynamic>) {
      throw Exception('Formato de resposta inválido.');
    }

    if (response.statusCode != 200) {
      throw Exception(dados['erro'] ?? 'Erro ao excluir fornecedor.');
    }

    return dados;
  }

  static Future cadastrarUsuario({
    required String nome,
    required String email,
    required String senha,
    required String tipoUsuario,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/usuarios'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'nome': nome,
        'email': email,
        'senha': senha,
        'tipo_usuario': tipoUsuario,
      }),
    );

    return jsonDecode(response.body);
  }

  static Future login({required String email, required String senha}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/usuarios/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'senha': senha}),
    );

    final dados = jsonDecode(response.body);

    if (response.statusCode == 200) {
      token = dados['token'];
      return dados;
    }

    return {'erro': dados['erro'] ?? 'E-mail ou senha inválidos.'};
  }

  static Future<Map<String, dynamic>> cadastrarEvento({
    required String tipoEvento,
    required int quantidadeConvidados,
    required String descricao,
    required String dataEvento,
    required String localEvento,
    required String cidadeEvento,
    required String estadoEvento,
    required int usuarioId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/eventos'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'tipo_evento': tipoEvento,
        'quantidade_convidados': quantidadeConvidados,
        'descricao': descricao,
        'data_evento': dataEvento,
        'local_evento': localEvento,
        'cidade_evento': cidadeEvento,
        'estado_evento': estadoEvento,
        'usuario_id': usuarioId,
      }),
    );

    final dados = jsonDecode(response.body);

    if (response.statusCode == 201 || response.statusCode == 200) {
      return Map<String, dynamic>.from(dados);
    }

    throw Exception(dados['erro'] ?? 'Não foi possível cadastrar o evento.');
  }

  static Future<List<dynamic>> buscarEventoUsuario() async {
    final response = await http.get(
      Uri.parse('$baseUrl/eventos/meus-eventos'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      return List<dynamic>.from(jsonDecode(response.body));
    }

    throw Exception(
      'Erro ao buscar eventos: '
      '${response.statusCode} - ${response.body}',
    );
  }

  static Future<Map<String, dynamic>> buscarEventoPorId(int eventoId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/eventos/$eventoId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(jsonDecode(response.body));
    }

    throw Exception(
      'Não foi possível buscar o evento: '
      '${response.statusCode} - ${response.body}',
    );
  }

  static Future<String> gerarTokenGaleria(int eventoId) async {
    final tokenAdmin = token;

    if (tokenAdmin == null || tokenAdmin.isEmpty) {
      throw Exception('Administrador não autenticado.');
    }

    final resposta = await http
        .post(
          Uri.parse('$baseUrl/eventos/$eventoId/galeria/qrcode'),
          headers: {
            'Authorization': 'Bearer $tokenAdmin',
            'Content-Type': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 25));

    final dados = jsonDecode(resposta.body);

    if (dados is! Map<String, dynamic>) {
      throw Exception('Resposta inválida do servidor.');
    }

    if (resposta.statusCode != 200) {
      throw Exception(dados['erro'] ?? 'Não foi possível gerar o QR Code.');
    }

    final tokenGaleria = dados['token_galeria']?.toString() ?? '';

    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(tokenGaleria)) {
      throw Exception('Token da galeria inválido.');
    }

    return tokenGaleria;
  }

  static dynamic _respostaConvidado(http.Response response) {
    dynamic dados;

    try {
      dados = jsonDecode(response.body);
    } catch (_) {
      throw Exception(
        'Resposta inválida do servidor '
        '(${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final mensagem = dados is Map
          ? dados['erro'] ?? 'Erro HTTP ${response.statusCode}'
          : 'Erro HTTP ${response.statusCode}';

      throw Exception(mensagem);
    }

    return dados;
  }

  static Future<Map<String, dynamic>> cadastrarConvidado({
    required String nome,
    required String email,
    required int eventoId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/convidados'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'nome': nome.trim(),
        'email': email.trim().toLowerCase(),
        'evento_id': eventoId,
      }),
    );

    return Map<String, dynamic>.from(_respostaConvidado(response));
  }

  static Future<List<dynamic>> buscarConvidados(int eventoId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/convidados/evento/$eventoId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    return List<dynamic>.from(_respostaConvidado(response));
  }

  static Future<Map<String, dynamic>> alterarStatusConvidado({
    required int convidadoId,
    required String status,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/convidados/$convidadoId/status'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'status_confirmacao': status}),
    );

    return Map<String, dynamic>.from(_respostaConvidado(response));
  }

  static Future<Map<String, dynamic>> excluirConvidado(int convidadoId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/convidados/$convidadoId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    return Map<String, dynamic>.from(_respostaConvidado(response));
  }

  static Future<Map<String, dynamic>> verificarStatusMercadoPago() async {
    final response = await http.get(
      Uri.parse('$baseUrl/mercadopago/status'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final dados = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(dados);
    }

    throw Exception(
      dados['erro'] ?? 'Não foi possível verificar o Mercado Pago.',
    );
  }

  static Future<String> conectarMercadoPago() async {
    if (token == null || token!.isEmpty) {
      throw Exception('Sessão do administrador não encontrada.');
    }

    final response = await http
        .post(
          Uri.parse('$baseUrl/mercadopago/conectar'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 25));

    dynamic dados;

    try {
      dados = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw Exception('Resposta inválida do servidor.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        dados is Map
            ? dados['erro']?.toString() ?? 'Não foi possível iniciar a conexão.'
            : 'Erro HTTP ${response.statusCode}.',
      );
    }

    if (dados is! Map) {
      throw Exception('Resposta inválida do Mercado Pago.');
    }

    final authorizationUrl = dados['authorizationUrl']?.toString();

    final uri = authorizationUrl == null
        ? null
        : Uri.tryParse(authorizationUrl);

    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'auth.mercadopago.com') {
      throw Exception('URL de autorização inválida.');
    }

    return authorizationUrl!;
  }

  static Future<Map<String, dynamic>> cadastrarPresente({
    required String nomePresente,
    required String descricao,
    required double? valor,
    required String linkLoja,
    required String statusProduto,
    required int eventoId,
    required String tipoPresente,
    required String icone,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/presentes'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'nome_presente': nomePresente,
        'descricao': descricao,
        'valor': valor,
        'link_loja': linkLoja,
        'status_produto': statusProduto,
        'evento_id': eventoId,
        'tipo_presente': tipoPresente,
        'icone': icone,
      }),
    );

    return Map<String, dynamic>.from(jsonDecode(response.body));
  }

  static Future<List<dynamic>> buscarPresentes(int eventoId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/presentes/evento/$eventoId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      return List<dynamic>.from(jsonDecode(response.body));
    }

    throw Exception(
      'Erro ao buscar presentes: '
      '${response.statusCode} - ${response.body}',
    );
  }

  static Future<Map<String, dynamic>> buscarContribuicoesPresente({
    required int eventoId,
    required int presenteId,
  }) async {
    final tokenAdmin = token;

    if (tokenAdmin == null || tokenAdmin.isEmpty) {
      throw Exception('Administrador não autenticado.');
    }

    if (eventoId <= 0 || presenteId <= 0) {
      throw ArgumentError('Evento ou presente inválido.');
    }

    final resposta = await http
        .get(
          Uri.parse(
            '$baseUrl/pagamentos/admin/$eventoId/'
            'presente/$presenteId/contribuicoes',
          ),
          headers: {
            'Authorization': 'Bearer $tokenAdmin',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 25));

    dynamic dados;

    try {
      dados = jsonDecode(utf8.decode(resposta.bodyBytes));
    } catch (_) {
      throw Exception(
        'Resposta inválida do servidor (${resposta.statusCode}).',
      );
    }

    if (resposta.statusCode != 200) {
      throw Exception(
        dados is Map
            ? dados['erro']?.toString() ??
                  'Não foi possível consultar as contribuições.'
            : 'Erro HTTP ${resposta.statusCode}.',
      );
    }

    if (dados is! Map<String, dynamic> || dados['contribuicoes'] is! List) {
      throw Exception('Formato de resposta inválido.');
    }

    return dados;
  }

  static Future<Map<String, dynamic>> editarPresente({
    required int presenteId,
    required String nomePresente,
    required String descricao,
    required double? valor,
    required String linkLoja,
    required String statusProduto,
    required String tipoPresente,
    required String icone,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/presentes/$presenteId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'nome_presente': nomePresente,
        'descricao': descricao,
        'valor': valor,
        'link_loja': linkLoja,
        'status_produto': statusProduto,
        'tipo_presente': tipoPresente,
        'icone': icone,
      }),
    );

    return Map<String, dynamic>.from(jsonDecode(response.body));
  }

  static Future<Map<String, dynamic>> excluirPresente(int presenteId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/presentes/$presenteId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    return Map<String, dynamic>.from(jsonDecode(response.body));
  }

  static Future<List<dynamic>> buscarFotosAdministrador(int eventoId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/fotos/admin/evento/$eventoId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final dados = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return List<dynamic>.from(dados);
    }

    throw Exception(
      dados is Map
          ? dados['erro'] ?? 'Erro ao buscar fotos.'
          : 'Erro ao buscar fotos: '
                '${response.statusCode}',
    );
  }

  static Future<List<dynamic>> buscarPresentesConvidado() async {
    String? accessToken = await obterTokenConvidado();

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Sessão do convidado não encontrada.');
    }

    Future<http.Response> consultar(String token) {
      return http.get(
        Uri.parse('$baseUrl/presentes/convidado'),
        headers: {'Authorization': 'Bearer $token'},
      );
    }

    var response = await consultar(accessToken);

    if (response.statusCode == 401) {
      accessToken = await renovarSessaoConvidado();

      if (accessToken == null || accessToken.isEmpty) {
        throw Exception(
          'Sua sessão expirou. '
          'Acesse o evento novamente.',
        );
      }

      response = await consultar(accessToken);
    }

    dynamic dados;

    try {
      dados = jsonDecode(response.body);
    } catch (_) {
      throw Exception('O servidor retornou uma resposta inválida.');
    }

    if (response.statusCode == 200) {
      if (dados is List) {
        return List<dynamic>.from(dados);
      }

      throw Exception('Formato de resposta dos presentes inválido.');
    }

    final mensagem = dados is Map
        ? dados['erro'] ?? 'Não foi possível buscar os presentes.'
        : 'Erro ao buscar presentes: '
              '${response.statusCode}';

    throw Exception(mensagem);
  }

  static Future<List<dynamic>> buscarMinhasFotosConvidado() async {
    String? accessToken = await obterTokenConvidado();

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Sessão do convidado não encontrada.');
    }

    var response = await http.get(
      Uri.parse('$baseUrl/fotos/convidado/minhas'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );

    if (response.statusCode == 401) {
      accessToken = await renovarSessaoConvidado();

      if (accessToken == null) {
        throw Exception(
          'Sua sessão expirou. '
          'Acesse o evento novamente.',
        );
      }

      response = await http.get(
        Uri.parse('$baseUrl/fotos/convidado/minhas'),
        headers: {'Authorization': 'Bearer $accessToken'},
      );
    }

    if (response.statusCode == 200) {
      return List<dynamic>.from(jsonDecode(response.body));
    }

    throw Exception(
      'Erro ao buscar suas fotos: '
      '${response.statusCode} - ${response.body}',
    );
  }

  static Future<Map<String, dynamic>> uploadFotosConvidado({
    required List<Uint8List> arquivosBytes,
    required List<String> nomesArquivos,
  }) async {
    if (arquivosBytes.isEmpty || arquivosBytes.length != nomesArquivos.length) {
      throw Exception('Seleção de fotos inválida.');
    }

    if (arquivosBytes.length > 5) {
      throw Exception('Você pode enviar no máximo 5 fotos por vez.');
    }

    String? accessToken = await obterTokenConvidado();

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Sessão do convidado não encontrada.');
    }

    Future<http.StreamedResponse> enviar(String token) async {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/fotos/convidado/upload'),
      );

      request.headers['Authorization'] = 'Bearer $token';

      for (int i = 0; i < arquivosBytes.length; i++) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'fotos',
            arquivosBytes[i],
            filename: nomesArquivos[i],
            contentType: _tipoImagem(nomesArquivos[i]),
          ),
        );
      }

      return request.send();
    }

    var response = await enviar(accessToken);

    if (response.statusCode == 401) {
      accessToken = await renovarSessaoConvidado();

      if (accessToken == null) {
        throw Exception(
          'Sua sessão expirou. '
          'Acesse o evento novamente.',
        );
      }

      response = await enviar(accessToken);
    }

    final resposta = await response.stream.bytesToString();

    dynamic dados;

    try {
      dados = jsonDecode(resposta);
    } catch (_) {
      throw Exception('O servidor retornou uma resposta inválida.');
    }

    if (response.statusCode == 201) {
      return Map<String, dynamic>.from(dados);
    }

    throw Exception(
      dados is Map
          ? dados['erro'] ?? 'Erro ao enviar fotos.'
          : 'Erro ao enviar fotos: '
                '${response.statusCode}',
    );
  }

  static Future<Map<String, dynamic>> uploadFotosAdministrador({
    required List<Uint8List> arquivosBytes,
    required List<String> nomesArquivos,
    required int eventoId,
  }) async {
    if (arquivosBytes.isEmpty || arquivosBytes.length != nomesArquivos.length) {
      throw Exception('Seleção de fotos inválida.');
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/fotos/admin/$eventoId/upload'),
    );

    request.headers['Authorization'] = 'Bearer $token';

    for (int i = 0; i < arquivosBytes.length; i++) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'fotos',
          arquivosBytes[i],
          filename: nomesArquivos[i],
          contentType: _tipoImagem(nomesArquivos[i]),
        ),
      );
    }

    final response = await request.send();

    final resposta = await response.stream.bytesToString();

    final dados = jsonDecode(resposta);

    if (response.statusCode == 201) {
      return Map<String, dynamic>.from(dados);
    }

    throw Exception(
      dados is Map
          ? dados['erro'] ?? 'Erro ao enviar fotos.'
          : 'Erro ao enviar fotos: '
                '${response.statusCode}',
    );
  }

  static Future<Map<String, dynamic>> uploadConvite({
    required Uint8List bytes,
    required String nomeArquivo,
    required int eventoId,
  }) async {
    final request = http.MultipartRequest(
      'PUT',
      Uri.parse('$baseUrl/eventos/$eventoId/convite'),
    );

    request.headers['Authorization'] = 'Bearer $token';

    request.files.add(
      http.MultipartFile.fromBytes(
        'convite',
        bytes,
        filename: nomeArquivo,
        contentType: _tipoImagem(nomeArquivo),
      ),
    );

    final response = await request.send();

    final resposta = await response.stream.bytesToString();

    dynamic dados;

    try {
      dados = jsonDecode(resposta);
    } catch (_) {
      return {
        'erro': 'O servidor retornou uma resposta inválida.',
        'status': response.statusCode,
      };
    }

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(dados);
    }

    if (dados is Map<String, dynamic>) {
      return {
        'erro': dados['erro'] ?? 'Erro ao enviar o convite',
        'status': response.statusCode,
      };
    }

    return {'erro': 'Erro ao enviar o convite', 'status': response.statusCode};
  }

  static Future<Map<String, dynamic>> uploadFundoConvite({
    required Uint8List bytes,
    required String nomeArquivo,
    required int eventoId,
  }) async {
    if (token == null || token!.isEmpty) {
      throw Exception('Administrador não autenticado.');
    }

    if (bytes.isEmpty) {
      throw Exception('A imagem selecionada está vazia.');
    }

    if (bytes.length > 10 * 1024 * 1024) {
      throw Exception('A imagem deve possuir até 10 MB.');
    }

    final nome = nomeArquivo.toLowerCase();

    if (!nome.endsWith('.jpg') &&
        !nome.endsWith('.jpeg') &&
        !nome.endsWith('.png') &&
        !nome.endsWith('.webp')) {
      throw Exception('Selecione uma imagem JPG, JPEG, PNG ou WEBP.');
    }

    final uri = Uri.parse('$baseUrl/eventos/$eventoId/fundo-convite');

    final requisicao = http.MultipartRequest('PUT', uri);

    requisicao.headers['Authorization'] = 'Bearer $token';

    requisicao.files.add(
      http.MultipartFile.fromBytes(
        'fundo',
        bytes,
        filename: nomeArquivo,
        contentType: _tipoImagem(nomeArquivo),
      ),
    );

    final respostaStream = await requisicao.send().timeout(
      const Duration(seconds: 60),
    );

    final resposta = await http.Response.fromStream(
      respostaStream,
    ).timeout(const Duration(seconds: 60));

    Map<String, dynamic> dados;

    try {
      final json = jsonDecode(resposta.body);

      if (json is! Map<String, dynamic>) {
        throw const FormatException('Resposta inválida.');
      }

      dados = json;
    } on FormatException {
      throw Exception(
        'Resposta inválida do servidor (${resposta.statusCode}).',
      );
    }

    if (resposta.statusCode == 200) {
      return dados;
    }

    throw Exception(
      dados['erro'] ?? 'Não foi possível atualizar o fundo do convite.',
    );
  }

  static Future<Map<String, dynamic>> buscarOrcamento(int eventoId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/orcamento/$eventoId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final dados = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(dados);
    }

    throw Exception(dados['erro'] ?? 'Erro ao buscar orçamento.');
  }

  static Future atualizarOrcamento({
    required int eventoId,
    required double orcamento,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/orcamento/$eventoId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'orcamento_total': orcamento}),
    );

    final dados = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return dados;
    }

    throw Exception(dados['erro'] ?? 'Erro ao atualizar orçamento.');
  }

  static Future<Map<String, dynamic>> enviarCodigoConvidado({
    required String codigoEvento,
    required String nome,
    required String email,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/convidados/enviar-codigo'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'codigo_evento': codigoEvento,
        'nome': nome,
        'email': email,
      }),
    );

    final dados = jsonDecode(response.body);

    if (response.statusCode != 200) {
      throw Exception(dados['erro'] ?? 'Não foi possível enviar o código.');
    }

    return Map<String, dynamic>.from(dados);
  }

  static Future<Map<String, dynamic>> validarCodigoConvidado({
    required String codigoEvento,
    required String email,
    required String codigo,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/convidados/validar-codigo'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'codigo_evento': codigoEvento,
        'email': email,
        'codigo': codigo,
      }),
    );

    final dados = jsonDecode(response.body);

    if (response.statusCode != 200) {
      throw Exception(dados['erro'] ?? 'Código inválido ou expirado.');
    }

    final sessao = Map<String, dynamic>.from(dados['sessao']);

    await _storage.delete(key: _checkoutContextKey);
    await _storage.delete(key: _checkoutPendenteKey);

    await _storage.write(key: _guestAccessKey, value: sessao['access_token']);

    await _storage.write(key: _guestRefreshKey, value: sessao['refresh_token']);

    await _storage.write(
      key: _guestIdKey,
      value: dados['convidado_id'].toString(),
    );

    await _storage.write(
      key: _guestEventIdKey,
      value: dados['evento_id'].toString(),
    );

    await _storage.write(
      key: _guestEmailKey,
      value: email.trim().toLowerCase(),
    );

    return Map<String, dynamic>.from(dados);
  }

  static Future<String?> obterTokenConvidado() async {
    return await _storage.read(key: _guestAccessKey);
  }

  static Future<String?> renovarSessaoConvidado() async {
    final refreshToken = await _storage.read(key: _guestRefreshKey);

    if (refreshToken == null || refreshToken.isEmpty) {
      return null;
    }

    final response = await http.post(
      Uri.parse('$baseUrl/convidados/renovar-sessao'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'refresh_token': refreshToken}),
    );

    if (response.statusCode != 200) {
      await limparSessaoConvidado();
      return null;
    }

    final dados = jsonDecode(response.body);

    final sessao = Map<String, dynamic>.from(dados['sessao']);

    await _storage.write(key: _guestAccessKey, value: sessao['access_token']);

    await _storage.write(key: _guestRefreshKey, value: sessao['refresh_token']);

    return sessao['access_token'];
  }

  static Future<void> logoutConvidado() async {
    final refreshToken = await _storage.read(key: _guestRefreshKey);

    try {
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await http.post(
          Uri.parse('$baseUrl/convidados/logout'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'refresh_token': refreshToken}),
        );
      }
    } finally {
      await limparSessaoConvidado();
    }
  }

  static Future<void> limparSessaoConvidado() async {
    await _storage.delete(key: _guestAccessKey);

    await _storage.delete(key: _guestRefreshKey);

    await _storage.delete(key: _guestIdKey);

    await _storage.delete(key: _guestEventIdKey);

    await _storage.delete(key: _guestEmailKey);

    await _storage.delete(key: _checkoutContextKey);

    await _storage.delete(key: _checkoutPendenteKey);
  }

  static Future<String?> obterEmailConvidado() async {
    return _storage.read(key: _guestEmailKey);
  }

  static Future<Map<String, dynamic>> _postPagamentoConvidado({
    required String rota,
    required Map<String, dynamic> corpo,
  }) async {
    String? accessToken = await obterTokenConvidado();

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Sessão do convidado não encontrada.');
    }

    Future<http.Response> enviar(String token) {
      return http
          .post(
            Uri.parse('$baseUrl$rota'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(corpo),
          )
          .timeout(const Duration(seconds: 25));
    }

    var resposta = await enviar(accessToken);

    if (resposta.statusCode == 401) {
      accessToken = await renovarSessaoConvidado();

      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Sua sessão expirou. Acesse o evento novamente.');
      }

      resposta = await enviar(accessToken);
    }

    dynamic dados;

    try {
      dados = jsonDecode(utf8.decode(resposta.bodyBytes));
    } catch (_) {
      throw Exception('O servidor retornou uma resposta inválida.');
    }

    if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
      throw Exception(
        dados is Map
            ? dados['erro']?.toString() ?? 'Erro HTTP ${resposta.statusCode}.'
            : 'Erro HTTP ${resposta.statusCode}.',
      );
    }

    if (dados is! Map) {
      throw Exception('Formato de resposta inválido.');
    }

    return Map<String, dynamic>.from(dados);
  }

  static Future<Map<String, dynamic>> criarPagamentoPixConvidado({
    required int presenteId,
    required String mensagem,
    required String emailPagador,
    required String idempotencyKey,
  }) {
    return _postPagamentoConvidado(
      rota: '/pagamentos/pix',
      corpo: {
        'presente_id': presenteId,
        'mensagem': mensagem,
        'email_pagador': emailPagador.trim().toLowerCase(),
        'idempotency_key': idempotencyKey,
      },
    );
  }

  static Future<Map<String, dynamic>> consultarStatusPix({
    required int pagamentoId,
  }) async {
    if (pagamentoId <= 0) {
      throw ArgumentError('Pagamento inválido.');
    }

    String? accessToken = await obterTokenConvidado();

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Sessão do convidado não encontrada.');
    }

    Future<http.Response> consultar(String token) {
      return http
          .get(
            Uri.parse('$baseUrl/pagamentos/pix/$pagamentoId/status'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));
    }

    var resposta = await consultar(accessToken);

    if (resposta.statusCode == 401) {
      accessToken = await renovarSessaoConvidado();

      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Sua sessão expirou. Acesse o evento novamente.');
      }

      resposta = await consultar(accessToken);
    }

    dynamic dados;

    try {
      dados = jsonDecode(utf8.decode(resposta.bodyBytes));
    } catch (_) {
      throw Exception('O servidor retornou uma resposta inválida.');
    }

    if (resposta.statusCode != 200) {
      throw Exception(
        dados is Map
            ? dados['erro']?.toString() ?? 'Erro ao consultar pagamento.'
            : 'Erro HTTP ${resposta.statusCode}.',
      );
    }

    if (dados is! Map) {
      throw Exception('Formato de resposta inválido.');
    }

    return Map<String, dynamic>.from(dados);
  }

  // ============================================================
  // CONTEXTO DE RETORNO DO CHECKOUT
  // ============================================================

  static const String _checkoutContextKey = 'guest_checkout_context';

  static const String _checkoutPendenteKey = 'guest_checkout_pending';

  static Future<void> salvarContextoCheckout(
    Map<String, dynamic> evento,
  ) async {
    final convidadoId = await _storage.read(key: _guestIdKey);

    final eventoId = await _storage.read(key: _guestEventIdKey);

    if (convidadoId == null || eventoId == null) {
      throw Exception('Sessão do convidado não encontrada.');
    }

    await _storage.write(
      key: _checkoutContextKey,
      value: jsonEncode({
        'convidado_id': convidadoId,
        'evento_id': eventoId,
        'evento': evento,
        'api_url': baseUrl,
      }),
    );
  }

  static Future<void> marcarRetornoCheckout() async {
    final evento = await recuperarContextoCheckout();

    if (evento == null) {
      throw Exception('Não foi possível recuperar o contexto do evento.');
    }

    await _storage.write(
      key: _checkoutPendenteKey,
      value: DateTime.now().toIso8601String(),
    );
  }

  static Future<Map<String, dynamic>?> recuperarContextoCheckout() async {
    final registro = await _storage.read(key: _checkoutContextKey);

    if (registro == null) return null;

    final convidadoId = await _storage.read(key: _guestIdKey);

    final eventoId = await _storage.read(key: _guestEventIdKey);

    try {
      final dados = jsonDecode(registro);

      if (dados is! Map ||
          convidadoId == null ||
          eventoId == null ||
          dados['convidado_id'] != convidadoId ||
          dados['evento_id'] != eventoId ||
          dados['api_url'] != baseUrl ||
          dados['evento'] is! Map) {
        return null;
      }

      return Map<String, dynamic>.from(dados['evento']);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> possuiRetornoCheckout() async {
    final registro = await _storage.read(key: _checkoutPendenteKey);

    if (registro == null) return false;

    final data = DateTime.tryParse(registro);

    if (data == null) return false;

    final duracao = DateTime.now().difference(data);

    return !duracao.isNegative && duracao <= const Duration(hours: 2);
  }

  static Future<void> limparRetornoCheckout() async {
    await _storage.delete(key: _checkoutPendenteKey);
  }

  static Future<Map<String, dynamic>> criarCheckoutPresenteConvidado({
    required int presenteId,
    required String mensagem,
    required String metodoPagamento,
    required String idempotencyKey,
  }) {
    if (metodoPagamento != 'CARTAO_CREDITO' && metodoPagamento != 'BOLETO') {
      throw ArgumentError('Método de pagamento inválido.');
    }

    return _postPagamentoConvidado(
      rota: '/pagamentos/checkout/presente',
      corpo: {
        'presente_id': presenteId,
        'mensagem': mensagem,
        'metodo_pagamento': metodoPagamento,
        'idempotency_key': idempotencyKey,
      },
    );
  }

  static dynamic _respostaGaleria(http.Response resposta) {
    dynamic dados;

    try {
      dados = jsonDecode(utf8.decode(resposta.bodyBytes));
    } catch (_) {
      throw Exception(
        'Resposta inválida do servidor (${resposta.statusCode}).',
      );
    }

    if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
      throw Exception(
        dados is Map
            ? dados['erro']?.toString() ?? 'Erro HTTP ${resposta.statusCode}.'
            : 'Erro HTTP ${resposta.statusCode}.',
      );
    }

    return dados;
  }

  static Future<Map<String, dynamic>> validarTokenGaleria(
    String tokenGaleria,
  ) async {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(tokenGaleria)) {
      throw Exception('Token da galeria inválido.');
    }

    final resposta = await http
        .get(Uri.parse('$baseUrl/galeria/acesso/$tokenGaleria'))
        .timeout(const Duration(seconds: 25));

    return Map<String, dynamic>.from(_respostaGaleria(resposta));
  }

  static Future<void> _salvarSessaoGaleria({
    required Map<String, dynamic> dados,
    required String tokenGaleria,
  }) async {
    final sessao = Map<String, dynamic>.from(dados['sessao']);

    final accessToken = sessao['access_token']?.toString() ?? '';

    final refreshToken = sessao['refresh_token']?.toString() ?? '';

    final regexToken = RegExp(r'^[a-f0-9]{64}$');

    if (!regexToken.hasMatch(accessToken) ||
        !regexToken.hasMatch(refreshToken)) {
      throw Exception('Sessão da galeria inválida.');
    }

    final eventoId = int.tryParse(dados['evento_id'].toString());

    final usuarioId = int.tryParse(dados['galeria_usuario_id'].toString());

    if (eventoId == null ||
        eventoId <= 0 ||
        usuarioId == null ||
        usuarioId <= 0) {
      throw Exception('Identificação da galeria inválida.');
    }

    await _storage.write(
      key: _galeriaSessaoKey,
      value: jsonEncode({
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'evento_id': eventoId,
        'galeria_usuario_id': usuarioId,
        'token_galeria': tokenGaleria,
        'api_url': baseUrl,
      }),
    );
  }

  static Future<Map<String, dynamic>?> obterSessaoGaleria() async {
    final valor = await _storage.read(key: _galeriaSessaoKey);

    if (valor == null || valor.isEmpty) {
      return null;
    }

    try {
      final dados = jsonDecode(valor);

      if (dados is! Map<String, dynamic>) {
        return null;
      }

      if (dados['api_url'] != baseUrl) {
        return null;
      }

      return dados;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> acessarGaleria({
    required String tokenGaleria,
    required String nome,
    required String email,
  }) async {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(tokenGaleria)) {
      throw Exception('Token da galeria inválido.');
    }

    final nomeLimpo = nome.trim();

    final emailLimpo = email.trim().toLowerCase();

    if (nomeLimpo.isEmpty || nomeLimpo.length > 80) {
      throw Exception('Informe um nome válido.');
    }

    if (emailLimpo.length > 100 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(emailLimpo)) {
      throw Exception('Informe um e-mail válido.');
    }

    final resposta = await http
        .post(
          Uri.parse('$baseUrl/galeria/acesso/$tokenGaleria'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'nome': nomeLimpo, 'email': emailLimpo}),
        )
        .timeout(const Duration(seconds: 25));

    final dados = Map<String, dynamic>.from(_respostaGaleria(resposta));

    await _salvarSessaoGaleria(dados: dados, tokenGaleria: tokenGaleria);

    return dados;
  }

  static Future<String?> obterTokenAcessoGaleria() async {
    final sessao = await obterSessaoGaleria();

    return sessao?['access_token']?.toString();
  }

  static Future<void> limparSessaoGaleria() async {
    await _storage.delete(key: _galeriaSessaoKey);
  }

  static Future<String?> renovarSessaoGaleria() async {
    if (_renovacaoGaleriaEmAndamento != null) {
      return await _renovacaoGaleriaEmAndamento!;
    }

    final renovacao = _executarRenovacaoGaleria();

    _renovacaoGaleriaEmAndamento = renovacao;

    try {
      return await renovacao;
    } finally {
      _renovacaoGaleriaEmAndamento = null;
    }
  }

  static Future<String?> _executarRenovacaoGaleria() async {
    final sessao = await obterSessaoGaleria();

    if (sessao == null) {
      return null;
    }

    final refreshToken = sessao['refresh_token']?.toString();

    final tokenGaleria = sessao['token_galeria']?.toString();

    if (refreshToken == null ||
        refreshToken.isEmpty ||
        tokenGaleria == null ||
        tokenGaleria.isEmpty) {
      return null;
    }

    final resposta = await http
        .post(
          Uri.parse('$baseUrl/galeria/renovar-sessao'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'refresh_token': refreshToken}),
        )
        .timeout(const Duration(seconds: 25));

    final sessaoAtual = await obterSessaoGaleria();

    if (sessaoAtual?['refresh_token'] != refreshToken) {
      return null;
    }

    if (resposta.statusCode == 401 || resposta.statusCode == 403) {
      await limparSessaoGaleria();

      return null;
    }

    final dados = Map<String, dynamic>.from(_respostaGaleria(resposta));

    if (dados['evento_id'].toString() != sessao['evento_id'].toString() ||
        dados['galeria_usuario_id'].toString() !=
            sessao['galeria_usuario_id'].toString()) {
      await limparSessaoGaleria();

      throw Exception('Sessão da galeria incompatível.');
    }

    await _salvarSessaoGaleria(dados: dados, tokenGaleria: tokenGaleria);

    return await obterTokenAcessoGaleria();
  }

  static Future<http.Response> _requisicaoGaleria(
    Future<http.Response> Function(String) executar,
  ) async {
    final sessaoInicial = await obterSessaoGaleria();

    String? accessToken = sessaoInicial?['access_token']?.toString();

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Sessão da galeria não encontrada.');
    }

    var resposta = await executar(accessToken);

    if (resposta.statusCode == 401) {
      final sessaoAtual = await obterSessaoGaleria();

      if (sessaoAtual == null ||
          sessaoAtual['evento_id'] != sessaoInicial?['evento_id'] ||
          sessaoAtual['galeria_usuario_id'] !=
              sessaoInicial?['galeria_usuario_id'] ||
          sessaoAtual['token_galeria'] != sessaoInicial?['token_galeria']) {
        throw Exception('A sessão da galeria foi alterada.');
      }

      final tokenAtual = sessaoAtual['access_token']?.toString();

      if (tokenAtual != null &&
          tokenAtual.isNotEmpty &&
          tokenAtual != accessToken) {
        accessToken = tokenAtual;
      } else {
        accessToken = await renovarSessaoGaleria();
      }

      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Sua sessão expirou. Acesse a galeria novamente.');
      }

      resposta = await executar(accessToken);
    }

    return resposta;
  }

  static Future<Map<String, dynamic>> consultarSessaoGaleria() async {
    final resposta = await _requisicaoGaleria(
      (accessToken) => http
          .get(
            Uri.parse('$baseUrl/galeria/sessao'),
            headers: {'Authorization': 'Bearer $accessToken'},
          )
          .timeout(const Duration(seconds: 25)),
    );

    return Map<String, dynamic>.from(_respostaGaleria(resposta));
  }

  static Future<List<dynamic>> buscarFotosGaleria() async {
    final resposta = await _requisicaoGaleria(
      (accessToken) => http
          .get(
            Uri.parse('$baseUrl/fotos/galeria/fotos'),
            headers: {'Authorization': 'Bearer $accessToken'},
          )
          .timeout(const Duration(seconds: 25)),
    );

    final dados = _respostaGaleria(resposta);

    if (dados is! List) {
      throw Exception('Formato das fotos inválido.');
    }

    return List<dynamic>.from(dados);
  }

  static Future<Map<String, dynamic>> uploadFotosGaleria({
    required List<Uint8List> arquivosBytes,
    required List<String> nomesArquivos,
  }) async {
    if (arquivosBytes.isEmpty || arquivosBytes.length != nomesArquivos.length) {
      throw Exception('Seleção de fotos inválida.');
    }

    if (arquivosBytes.length > 5) {
      throw Exception('Você pode enviar no máximo 5 fotos por vez.');
    }

    const tiposPermitidos = [
      'image/jpeg',
      'image/png',
      'image/webp',
      'image/gif',
    ];

    for (int i = 0; i < arquivosBytes.length; i++) {
      if (arquivosBytes[i].isEmpty) {
        throw Exception('Uma das imagens selecionadas está vazia.');
      }

      if (arquivosBytes[i].length > 10 * 1024 * 1024) {
        throw Exception('Cada foto deve possuir até 10 MB.');
      }

      final tipo = _tipoImagem(nomesArquivos[i]);

      if (tipo == null ||
          !tiposPermitidos.contains('${tipo.type}/${tipo.subtype}')) {
        throw Exception('Selecione imagens JPG, PNG, WEBP ou GIF.');
      }
    }

    final resposta = await _requisicaoGaleria((accessToken) async {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/fotos/galeria/upload'),
      );

      request.headers['Authorization'] = 'Bearer $accessToken';

      for (int i = 0; i < arquivosBytes.length; i++) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'fotos',
            arquivosBytes[i],
            filename: nomesArquivos[i],
            contentType: _tipoImagem(nomesArquivos[i]),
          ),
        );
      }

      final respostaStream = await request.send().timeout(
        const Duration(minutes: 3),
      );

      return await http.Response.fromStream(
        respostaStream,
      ).timeout(const Duration(minutes: 3));
    });

    return Map<String, dynamic>.from(_respostaGaleria(resposta));
  }

  static String _obterTokenAdminGaleria() {
    final tokenAdmin = token;

    if (tokenAdmin == null || tokenAdmin.isEmpty) {
      throw Exception('Administrador não autenticado.');
    }

    return tokenAdmin;
  }

  static Future<Map<String, dynamic>> adicionarParticipanteGaleria({
    required int eventoId,
    required String email,
  }) async {
    final tokenAdmin = _obterTokenAdminGaleria();

    final resposta = await http
        .post(
          Uri.parse('$baseUrl/galeria/participantes/$eventoId'),
          headers: {
            'Authorization': 'Bearer $tokenAdmin',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'email': email.trim().toLowerCase()}),
        )
        .timeout(const Duration(seconds: 25));

    return Map<String, dynamic>.from(_respostaGaleria(resposta));
  }

  static Future<List<dynamic>> listarParticipantesGaleria(int eventoId) async {
    final tokenAdmin = _obterTokenAdminGaleria();

    final resposta = await http
        .get(
          Uri.parse('$baseUrl/galeria/participantes/$eventoId'),
          headers: {'Authorization': 'Bearer $tokenAdmin'},
        )
        .timeout(const Duration(seconds: 25));

    final dados = _respostaGaleria(resposta);

    if (dados is! List) {
      throw Exception('Lista de participantes inválida.');
    }

    return List<dynamic>.from(dados);
  }

  static Future<Map<String, dynamic>> removerParticipanteGaleria({
    required int eventoId,
    required int participanteId,
  }) async {
    final tokenAdmin = _obterTokenAdminGaleria();

    final resposta = await http
        .delete(
          Uri.parse(
            '$baseUrl/galeria/participantes/'
            '$eventoId/$participanteId',
          ),
          headers: {'Authorization': 'Bearer $tokenAdmin'},
        )
        .timeout(const Duration(seconds: 25));

    return Map<String, dynamic>.from(_respostaGaleria(resposta));
  }

  static Future<void> excluirFotoAdministrador({
    required int eventoId,
    required int fotoId,
  }) async {
    final tokenAdmin = token;

    if (tokenAdmin == null || tokenAdmin.isEmpty) {
      throw Exception('Administrador não autenticado.');
    }

    final resposta = await http
        .delete(
          Uri.parse('$baseUrl/fotos/admin/$eventoId/$fotoId'),
          headers: {'Authorization': 'Bearer $tokenAdmin'},
        )
        .timeout(const Duration(seconds: 25));

    _respostaGaleria(resposta);
  }
}
