import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../services/api_service.dart';
import 'galeria_acesso_screen.dart';

class GaleriaPublicaScreen extends StatefulWidget {
  final String tokenGaleria;
  final Map<String, dynamic> evento;
  final Map<String, dynamic> usuario;

  const GaleriaPublicaScreen({
    super.key,
    required this.tokenGaleria,
    required this.evento,
    required this.usuario,
  });

  @override
  State<GaleriaPublicaScreen> createState() => _GaleriaPublicaScreenState();
}

class _GaleriaPublicaScreenState extends State<GaleriaPublicaScreen> {
  static const Color fundo = Color(0xFF1C052E);
  static const Color painel = Color(0xFF382047);
  static const Color borda = Color(0xFF765180);
  static const Color magenta = Color(0xFFE000B8);
  static const Color lilas = Color(0xFFF7E2F5);

  List<dynamic> fotos = [];

  bool carregando = true;
  bool enviando = false;
  bool saindo = false;
  bool participanteAutorizado = false;

  String nome = '';
  String? erro;

  @override
  void initState() {
    super.initState();

    nome = widget.usuario['nome']?.toString() ?? '';

    carregarFotos();
  }

  String mensagemErro(Object erro) {
    return erro.toString().replaceFirst('Exception: ', '');
  }

  void aviso(String mensagem) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensagem), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> validarSessaoLocal() async {
    final sessao = await ApiService.obterSessaoGaleria();

    if (sessao == null ||
        sessao['token_galeria'] != widget.tokenGaleria ||
        sessao['evento_id'].toString() !=
            widget.evento['evento_id'].toString() ||
        sessao['galeria_usuario_id'].toString() !=
            widget.usuario['galeria_usuario_id'].toString()) {
      throw Exception('Sua sessão foi alterada. Acesse novamente.');
    }
  }

  Future<void> carregarFotos() async {
    if (!mounted || saindo) return;

    setState(() {
      carregando = true;
      erro = null;
      fotos = [];
    });

    try {
      await validarSessaoLocal();

      final respostaSessao = await ApiService.consultarSessaoGaleria();

      final usuario = Map<String, dynamic>.from(respostaSessao['usuario']);

      if (usuario['evento_id'].toString() !=
              widget.evento['evento_id'].toString() ||
          usuario['galeria_usuario_id'].toString() !=
              widget.usuario['galeria_usuario_id'].toString()) {
        throw Exception('Sessão incompatível com a galeria.');
      }

      final resultado = await ApiService.buscarFotosGaleria();

      await validarSessaoLocal();

      if (!mounted) return;

      setState(() {
        fotos = resultado;

        participanteAutorizado = usuario['participante_autorizado'] == true;

        nome = usuario['nome']?.toString() ?? nome;

        carregando = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        fotos = [];
        participanteAutorizado = false;
        erro = mensagemErro(e);
        carregando = false;
      });
    }
  }

  Future<void> selecionarFotos() async {
    if (enviando || carregando || saindo || erro != null) {
      return;
    }

    setState(() => enviando = true);

    try {
      await validarSessaoLocal();

      final arquivos = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'gif'],
      );

      if (arquivos.isEmpty) return;

      if (arquivos.length > 5) {
        throw Exception('Você pode enviar no máximo 5 fotos por vez.');
      }

      final List<Uint8List> arquivosBytes = [];
      final List<String> nomesArquivos = [];

      for (final arquivo in arquivos) {
        final bytes = await arquivo.readAsBytes();

        if (bytes.isEmpty) {
          throw Exception('Uma das fotos selecionadas está vazia.');
        }

        if (bytes.length > 10 * 1024 * 1024) {
          throw Exception('A foto ${arquivo.name} ultrapassa 10 MB.');
        }

        arquivosBytes.add(bytes);
        nomesArquivos.add(arquivo.name);
      }

      if (!mounted) return;

      await validarSessaoLocal();

      final resposta = await ApiService.uploadFotosGaleria(
        arquivosBytes: arquivosBytes,
        nomesArquivos: nomesArquivos,
      );

      if (!mounted) return;

      aviso(resposta['mensagem']?.toString() ?? 'Fotos enviadas com sucesso!');

      await carregarFotos();
    } catch (e) {
      if (!mounted) return;

      aviso(mensagemErro(e));

      // Atualiza a galeria caso parte do envio
      // tenha sido concluída pelo servidor.
      await carregarFotos();
    } finally {
      if (mounted) {
        setState(() => enviando = false);
      }
    }
  }

  Future<void> sairGaleria() async {
    if (enviando || carregando || saindo) return;

    setState(() => saindo = true);

    try {
      final sessao = await ApiService.obterSessaoGaleria();

      if (sessao != null &&
          sessao['token_galeria'] == widget.tokenGaleria &&
          sessao['galeria_usuario_id'].toString() ==
              widget.usuario['galeria_usuario_id'].toString()) {
        await ApiService.limparSessaoGaleria();
      }

      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          settings: RouteSettings(
            name: '/galeria/acesso/${widget.tokenGaleria}',
          ),
          builder: (_) =>
              GaleriaAcessoScreen(tokenGaleria: widget.tokenGaleria),
        ),
      );
    } catch (e) {
      aviso(mensagemErro(e));
    } finally {
      if (mounted) {
        setState(() => saindo = false);
      }
    }
  }

  Future<void> visualizarFoto(Map<String, dynamic> foto) async {
    final fotoId = foto['foto_id'].toString();

    await carregarFotos();

    if (!mounted || erro != null) return;

    final fotosEncontradas = fotos.where(
      (item) => item['foto_id'].toString() == fotoId,
    );

    if (fotosEncontradas.isEmpty) {
      aviso('Esta foto não está mais disponível.');
      return;
    }

    final fotoAtual = Map<String, dynamic>.from(fotosEncontradas.first);

    final url = fotoAtual['url_foto']?.toString() ?? '';

    if (url.isEmpty) {
      aviso('Imagem indisponível.');
      return;
    }

    final autor = fotoAtual['nome_convidado']?.toString() ?? 'Administrador';

    await showDialog<void>(
      context: context,

      builder: (dialogContext) {
        return Dialog(
          backgroundColor: fundo,
          insetPadding: const EdgeInsets.all(16),

          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850, maxHeight: 760),

            child: Padding(
              padding: const EdgeInsets.all(16),

              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Visualizar foto',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      IconButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),

                  Flexible(
                    child: InteractiveViewer(
                      minScale: 1,
                      maxScale: 5,

                      child: Image.network(
                        url,
                        fit: BoxFit.contain,

                        errorBuilder: (context, error, stackTrace) {
                          return const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('Não foi possível carregar a foto.'),
                          );
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  Text(
                    'Enviada por: $autor',
                    style: const TextStyle(color: lilas),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget cabecalho() {
    final descricao = widget.evento['descricao']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Galeria do evento',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),

        if (descricao.trim().isNotEmpty) ...[
          const SizedBox(height: 8),

          Text(
            descricao,
            style: const TextStyle(
              color: lilas,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],

        const SizedBox(height: 12),

        Text(
          'Olá, $nome! Reviva os melhores momentos.',
          style: const TextStyle(color: lilas, fontSize: 16),
        ),
      ],
    );
  }

  Widget painelPermissoes() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: painel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borda),
      ),

      child: Row(
        children: [
          Icon(
            participanteAutorizado
                ? Icons.verified_user_outlined
                : Icons.person_outline,

            color: lilas,
            size: 34,
          ),

          const SizedBox(width: 15),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  participanteAutorizado
                      ? 'Participante autorizado'
                      : 'Minha galeria',

                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  participanteAutorizado
                      ? 'Você pode visualizar todas as fotos do evento.'
                      : 'Você pode visualizar as fotos que enviou.',

                  style: const TextStyle(color: lilas, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget botaoAdicionarFotos() {
    return SizedBox(
      width: double.infinity,

      child: ElevatedButton.icon(
        onPressed: enviando || carregando || saindo || erro != null
            ? null
            : selecionarFotos,

        style: ElevatedButton.styleFrom(
          backgroundColor: magenta,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 58),
        ),

        icon: enviando
            ? const SizedBox(
                width: 20,
                height: 20,

                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.add_photo_alternate_outlined),

        label: Text(
          enviando ? 'Enviando fotos...' : 'Adicionar fotos',

          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
      ),
    );
  }

  Widget cardFoto(Map<String, dynamic> foto) {
    final url = foto['url_foto']?.toString() ?? '';

    return Material(
      color: painel,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,

      child: InkWell(
        onTap: carregando || enviando || saindo
            ? null
            : () => visualizarFoto(foto),

        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url.isNotEmpty)
              Image.network(
                url,
                fit: BoxFit.cover,

                errorBuilder: (context, error, stackTrace) {
                  return const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      size: 40,
                      color: lilas,
                    ),
                  );
                },
              )
            else
              const Center(
                child: Icon(
                  Icons.image_not_supported_outlined,
                  size: 40,
                  color: lilas,
                ),
              ),

            Positioned(
              bottom: 8,
              right: 8,

              child: Container(
                padding: const EdgeInsets.all(7),

                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),

                child: const Icon(Icons.zoom_in, size: 20, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget gradeFotos() {
    if (fotos.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 50),

        child: Column(
          children: [
            Icon(Icons.photo_library_outlined, size: 65, color: lilas),

            SizedBox(height: 15),

            Text(
              'Nenhuma foto disponível.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, color: lilas),
            ),

            SizedBox(height: 8),

            Text(
              'Adicione fotos e compartilhe suas lembranças.',
              textAlign: TextAlign.center,
              style: TextStyle(color: lilas),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),

      itemCount: fotos.length,

      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 230,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1,
      ),

      itemBuilder: (context, index) {
        return cardFoto(Map<String, dynamic>.from(fotos[index]));
      },
    );
  }

  Widget painelErro() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 35),

      child: Column(
        children: [
          const Icon(Icons.error_outline, size: 55, color: lilas),

          const SizedBox(height: 16),

          Text(
            erro ?? 'Erro ao carregar a galeria.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17),
          ),

          const SizedBox(height: 20),

          OutlinedButton.icon(
            onPressed: carregarFotos,
            icon: const Icon(Icons.refresh),
            label: const Text('Tentar novamente'),
          ),

          const SizedBox(height: 10),

          TextButton(
            onPressed: sairGaleria,
            child: const Text('Acessar novamente'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundo,

      appBar: AppBar(
        backgroundColor: fundo,
        automaticallyImplyLeading: false,

        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.camera_alt_outlined, color: magenta),

            SizedBox(width: 10),

            Text(
              'Momentz',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ],
        ),

        actions: [
          IconButton(
            tooltip: 'Sair da galeria',
            onPressed: enviando || carregando || saindo ? null : sairGaleria,
            icon: const Icon(Icons.logout),
          ),

          const SizedBox(width: 10),
        ],
      ),

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1150),

            child: RefreshIndicator(
              onRefresh: () async {
                if (!enviando && !carregando && !saindo) {
                  await carregarFotos();
                }
              },

              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),

                children: [
                  cabecalho(),

                  const SizedBox(height: 24),

                  if (!carregando && erro == null) ...[
                    painelPermissoes(),

                    const SizedBox(height: 22),

                    botaoAdicionarFotos(),

                    const SizedBox(height: 10),

                    const Text(
                      'Até 5 fotos por envio, com 10 MB por foto.',
                      textAlign: TextAlign.center,

                      style: TextStyle(fontSize: 12, color: lilas),
                    ),
                  ],

                  const SizedBox(height: 25),

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          participanteAutorizado
                              ? 'Fotos do evento'
                              : 'Minhas fotos',

                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      if (!carregando && erro == null)
                        Text(
                          '${fotos.length} fotos',
                          style: const TextStyle(color: lilas),
                        ),

                      IconButton(
                        tooltip: 'Atualizar galeria',

                        onPressed: carregando || enviando || saindo
                            ? null
                            : carregarFotos,

                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  if (carregando)
                    const Padding(
                      padding: EdgeInsets.all(40),

                      child: Center(
                        child: CircularProgressIndicator(color: magenta),
                      ),
                    )
                  else if (erro != null)
                    painelErro()
                  else
                    gradeFotos(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
