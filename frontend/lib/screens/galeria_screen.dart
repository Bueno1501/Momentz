import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import 'package:file_picker/file_picker.dart';
import '../services/download_service.dart';
import 'package:qr_flutter/qr_flutter.dart';

class GaleriaScreen extends StatefulWidget {
  final int eventoId;

  const GaleriaScreen({super.key, required this.eventoId});

  @override
  State<GaleriaScreen> createState() => _GaleriaScreenState();
}

class _GaleriaScreenState extends State<GaleriaScreen> {
  List<dynamic> fotos = [];
  List<dynamic> participantesAutorizados = [];

  bool carregando = true;
  bool enviando = false;
  bool gerandoQrCode = false;
  bool adicionandoParticipante = false;
  bool carregandoParticipantes = true;
  bool removendoParticipante = false;
  bool excluindoFoto = false;
  bool baixandoFoto = false;

  String? erroParticipantes;

  final TextEditingController emailParticipanteController =
      TextEditingController();

  static const Color fundoGaleria = Color(0xFF1C052E);
  static const Color fundoPainel = Color(0xFF382047);
  static const Color bordaPainel = Color(0xFF765180);

  static const Color roxoEscuro = Color(0xFF210020);
  static const Color magenta = Color(0xFFE000B8);
  static const Color lilas = Color(0xFFF7E2F5);

  @override
  void initState() {
    super.initState();
    carregarFotos();
    carregarParticipantes();
  }

  @override
  void dispose() {
    emailParticipanteController.dispose();
    super.dispose();
  }

  Future<void> carregarFotos() async {
    if (mounted) {
      setState(() => carregando = true);
    }

    try {
      final lista = await ApiService.buscarFotosAdministrador(widget.eventoId);

      if (!mounted) return;

      setState(() {
        fotos = lista;
        carregando = false;
      });

      debugPrint('FOTOS RECEBIDAS: ${lista.length}');

      if (lista.isNotEmpty) {
        debugPrint('PRIMEIRA FOTO: ${lista.first['url_foto']}');
      }
    } catch (erro) {
      debugPrint('ERRO AO BUSCAR FOTOS: $erro');

      if (!mounted) return;

      setState(() => carregando = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao carregar galeria: $erro')),
      );
    }
  }

  Future<void> selecionarFotos() async {
    if (enviando) return;

    try {
      final arquivos = await FilePicker.pickFiles(type: FileType.image);

      if (!mounted || arquivos.isEmpty) return;

      if (arquivos.length > 20) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Você pode enviar no máximo 20 fotos por vez.'),
          ),
        );
        return;
      }

      final List<Uint8List> arquivosBytes = [];
      final List<String> nomesArquivos = [];

      for (final arquivo in arquivos) {
        final bytes = await arquivo.readAsBytes();

        if (bytes.isEmpty) {
          throw Exception('Não foi possível ler ${arquivo.name}.');
        }

        arquivosBytes.add(bytes);
        nomesArquivos.add(arquivo.name);
      }

      if (!mounted) return;

      setState(() => enviando = true);

      final resposta = await ApiService.uploadFotosAdministrador(
        arquivosBytes: arquivosBytes,
        nomesArquivos: nomesArquivos,
        eventoId: widget.eventoId,
      );

      await carregarFotos();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(resposta['mensagem'] ?? 'Fotos enviadas com sucesso!'),
        ),
      );
    } catch (erro) {
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: roxoEscuro,
            icon: const Icon(
              Icons.warning_amber_rounded,
              color: magenta,
              size: 48,
            ),
            title: const Text(
              'Erro ao enviar fotos',
              style: TextStyle(color: Colors.white),
            ),
            content: Text(
              erro.toString().replaceFirst('Exception: ', ''),
              textAlign: TextAlign.center,
              style: const TextStyle(color: lilas),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('OK', style: TextStyle(color: magenta)),
              ),
            ],
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() => enviando = false);
      }
    }
  }

  Future<void> baixarFoto(String urlFoto, String nomeArquivo) async {
    if (!mounted || baixandoFoto) return;

    setState(() {
      baixandoFoto = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Preparando download da foto...')),
    );

    try {
      final baixou = await DownloadService.baixarFoto(
        urlFoto: urlFoto,
        nomeArquivo: nomeArquivo,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      if (!baixou) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.green,
          content: Text('Download da foto solicitado!'),
        ),
      );
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text(
            'Erro ao baixar foto. Atualize a galeria '
            'e tente novamente.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          baixandoFoto = false;
        });
      }
    }
  }

  Future<void> gerarQrCodeGaleria() async {
    if (gerandoQrCode) return;

    final eventoId = widget.eventoId;

    setState(() => gerandoQrCode = true);

    try {
      final tokenGaleria = await ApiService.gerarTokenGaleria(eventoId);

      if (!mounted || widget.eventoId != eventoId) return;

      const enderecoPublico = String.fromEnvironment(
        'PUBLIC_WEB_URL',
        defaultValue: '',
      );

      final Uri enderecoBase;

      if (enderecoPublico.isNotEmpty) {
        enderecoBase = Uri.parse(enderecoPublico);
      } else if (kIsWeb) {
        enderecoBase = Uri.base;
      } else {
        throw Exception('O endereço público do MOMENTZ não foi configurado.');
      }

      if (enderecoBase.scheme != 'https' && enderecoBase.scheme != 'http') {
        throw Exception('Endereço público inválido.');
      }

      final linkGaleria = enderecoBase
          .resolve('/galeria/acesso/$tokenGaleria')
          .toString();

      await mostrarQrCodeGaleria(linkGaleria);
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erro ao gerar QR Code: $erro')));
    } finally {
      if (mounted) {
        setState(() => gerandoQrCode = false);
      }
    }
  }

  Future<void> baixarQrCodeGaleria(String linkGaleria) async {
    final eventoId = widget.eventoId;

    try {
      final painter = QrPainter(
        data: linkGaleria,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        gapless: true,
      );

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 2400, 2400),
        Paint()..color = Colors.white,
      );

      canvas.translate(300, 300);

      painter.paint(canvas, const Size(1800, 1800));

      final picture = recorder.endRecording();

      final imagem = await picture.toImage(2400, 2400);

      picture.dispose();

      final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);

      imagem.dispose();

      if (dados == null) {
        throw Exception('Não foi possível gerar a imagem.');
      }

      final bytes = dados.buffer.asUint8List(
        dados.offsetInBytes,
        dados.lengthInBytes,
      );

      if (!mounted || widget.eventoId != eventoId) return;

      final arquivo = await FilePicker.saveFile(
        dialogTitle: 'Baixar QR Code da galeria',
        fileName: 'Momentz_QRCode_Evento_$eventoId.png',
        bytes: bytes,
      );

      if (!mounted || arquivo == null) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('QR Code exportado com sucesso!')),
      );
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erro ao baixar QR Code: $erro')));
    }
  }

  Future<void> mostrarQrCodeGaleria(String linkGaleria) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: roxoEscuro,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.qr_code_2, color: magenta, size: 32),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'QR Code da galeria',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                        },
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  const Text(
                    'Compartilhe os melhores momentos!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: lilas,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'Escaneie o QR Code com a câmera do celular '
                    'para acessar a galeria e enviar fotos do evento.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: lilas, fontSize: 14, height: 1.5),
                  ),

                  const SizedBox(height: 24),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: QrImageView(
                      data: linkGaleria,
                      version: QrVersions.auto,
                      size: 240,
                      backgroundColor: Colors.white,
                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                    ),
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'Link de acesso à galeria',
                    style: TextStyle(color: lilas, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 8),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF390038),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: magenta),
                    ),
                    child: SelectableText(
                      linkGaleria,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: magenta,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: linkGaleria),
                        );

                        if (!mounted) return;

                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Link copiado com sucesso!'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('Copiar link'),
                    ),
                  ),

                  const SizedBox(height: 10),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: magenta,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: () => baixarQrCodeGaleria(linkGaleria),
                      icon: const Icon(Icons.download),
                      label: const Text('Baixar QR Code'),
                    ),
                  ),

                  const SizedBox(height: 10),

                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: lilas,
                        side: const BorderSide(color: magenta),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: () {
                        Navigator.pop(dialogContext);
                      },
                      child: const Text('Fechar'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> excluirFoto(int fotoId) async {
    if (!mounted || excluindoFoto) return;

    setState(() {
      excluindoFoto = true;
    });

    try {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: roxoEscuro,

            title: const Text(
              'Excluir foto?',
              style: TextStyle(color: Colors.white),
            ),

            content: const Text(
              'Esta foto será excluída permanentemente '
              'da galeria do evento.\n\n'
              'Essa ação não poderá ser desfeita.',
              style: TextStyle(color: Colors.white70),
            ),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text(
                  'Cancelar',
                  style: TextStyle(color: Colors.white),
                ),
              ),

              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                child: const Text('Excluir foto'),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmar != true) return;

      await ApiService.excluirFotoAdministrador(
        eventoId: widget.eventoId,
        fotoId: fotoId,
      );

      if (!mounted) return;

      setState(() {
        fotos.removeWhere(
          (foto) => foto['foto_id'].toString() == fotoId.toString(),
        );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.green,
          content: Text('Foto excluída com sucesso!'),
        ),
      );

      await carregarFotos();
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text(erro.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          excluindoFoto = false;
        });
      }
    }
  }

  void visualizarFoto(Map<String, dynamic> foto) {
    final urlFoto = foto['url_foto']?.toString() ?? '';

    if (urlFoto.isEmpty) return;

    final nomeAutor = foto['nome_convidado']?.toString().trim() ?? '';

    final convidadoId = foto['convidado_id'];
    final galeriaUsuarioId = foto['galeria_usuario_id'];

    final String enviadoPor;

    if (nomeAutor.isNotEmpty) {
      enviadoPor = nomeAutor;
    } else if (galeriaUsuarioId != null) {
      enviadoPor = 'Participante da galeria';
    } else if (convidadoId != null) {
      enviadoPor = 'Convidado';
    } else {
      enviadoPor = 'Administrador';
    }

    showDialog(
      context: context,
      builder: (context) {
        final alturaTela = MediaQuery.of(context).size.height;

        return Dialog(
          child: SizedBox(
            width: 600,
            height: alturaTela * 0.78,
            child: Column(
              children: [
                // IMAGEM
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: InteractiveViewer(
                      child: Image.network(
                        urlFoto,
                        fit: BoxFit.contain,
                        width: double.infinity,
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Icon(Icons.broken_image, size: 50),
                          );
                        },
                      ),
                    ),
                  ),
                ),

                const Divider(height: 1),

                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.person_outline,
                        color: Colors.purple,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Foto enviada por',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                            Text(
                              enviadoPor,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1),

                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        onPressed: () => baixarFoto(
                          urlFoto,
                          foto['nome_arquivo']?.toString() ?? '',
                        ),
                        icon: const Icon(Icons.download),
                        label: const Text('Baixar'),
                      ),
                      TextButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                        label: const Text('Fechar'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  ButtonStyle estiloBotaoGaleria() {
    return ElevatedButton.styleFrom(
      backgroundColor: magenta,
      foregroundColor: Colors.white,
      disabledBackgroundColor: const Color(0xFF75406D),
      disabledForegroundColor: Colors.white70,
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  Future<void> adicionarParticipante() async {
    if (!mounted || adicionandoParticipante) return;

    final email = emailParticipanteController.text.trim().toLowerCase();

    final emailValido = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

    if (!emailValido.hasMatch(email) || email.length > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe um e-mail válido.')),
      );
      return;
    }

    setState(() {
      adicionandoParticipante = true;
    });

    try {
      await ApiService.adicionarParticipanteGaleria(
        eventoId: widget.eventoId,
        email: email,
      );

      if (!mounted) return;

      emailParticipanteController.clear();

      await carregarParticipantes();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.green,
          content: Text('Participante autorizado com sucesso!'),
        ),
      );
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text(erro.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          adicionandoParticipante = false;
        });
      }
    }
  }

  Future<void> carregarParticipantes() async {
    if (!mounted) return;

    setState(() {
      carregandoParticipantes = true;
      erroParticipantes = null;
    });

    try {
      final lista = await ApiService.listarParticipantesGaleria(
        widget.eventoId,
      );

      if (!mounted) return;

      setState(() {
        participantesAutorizados = lista;
      });
    } catch (erro) {
      if (!mounted) return;

      setState(() {
        participantesAutorizados = [];
        erroParticipantes = 'Não foi possível carregar os participantes.';
      });
    } finally {
      if (mounted) {
        setState(() {
          carregandoParticipantes = false;
        });
      }
    }
  }

  Future<void> removerParticipante(int participanteId, String email) async {
    if (!mounted ||
        removendoParticipante ||
        adicionandoParticipante ||
        carregandoParticipantes) {
      return;
    }

    setState(() {
      removendoParticipante = true;
    });

    try {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: roxoEscuro,

            title: const Text(
              'Remover autorização?',
              style: TextStyle(color: Colors.white),
            ),

            content: Text(
              'Deseja remover o acesso de $email '
              'à galeria completa do evento?\n\n'
              'As fotos enviadas por esse participante '
              'não serão excluídas.',
              style: const TextStyle(color: Colors.white70),
            ),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text(
                  'Cancelar',
                  style: TextStyle(color: Colors.white),
                ),
              ),

              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                child: const Text('Remover'),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmar != true) return;

      await ApiService.removerParticipanteGaleria(
        eventoId: widget.eventoId,
        participanteId: participanteId,
      );

      if (!mounted) return;

      setState(() {
        participantesAutorizados.removeWhere(
          (participante) =>
              participante['participante_id'].toString() ==
              participanteId.toString(),
        );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.green,
          content: Text('Autorização removida com sucesso!'),
        ),
      );

      await carregarParticipantes();
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text(erro.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          removendoParticipante = false;
        });
      }
    }
  }

  Widget painelParticipantesAutorizados() {
    final ocupado =
        carregandoParticipantes ||
        adicionandoParticipante ||
        removendoParticipante;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: fundoPainel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: bordaPainel),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.people_outline, color: magenta, size: 26),

              const SizedBox(width: 10),

              const Expanded(
                child: Text(
                  'Participantes autorizados',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              IconButton(
                tooltip: 'Atualizar participantes',
                onPressed: ocupado ? null : carregarParticipantes,
                icon: const Icon(Icons.refresh, color: lilas),
              ),
            ],
          ),

          const SizedBox(height: 8),

          const Text(
            'Participantes com acesso a todas as '
            'fotos deste evento.',
            style: TextStyle(color: lilas, fontSize: 14),
          ),

          const SizedBox(height: 16),

          if (carregandoParticipantes)
            const Center(child: CircularProgressIndicator(color: magenta))
          else if (erroParticipantes != null)
            Text(
              erroParticipantes!,
              style: const TextStyle(color: Colors.redAccent),
            )
          else if (participantesAutorizados.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'Nenhum participante autorizado.',
                  style: TextStyle(color: lilas),
                ),
              ),
            )
          else ...[
            Text(
              '${participantesAutorizados.length} '
              'participante(s) autorizado(s)',
              style: const TextStyle(color: lilas, fontSize: 13),
            ),

            const SizedBox(height: 12),

            ...participantesAutorizados.map((participante) {
              final email = participante['email']?.toString() ?? '';

              final participanteId = int.tryParse(
                participante['participante_id'].toString(),
              );

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),

                decoration: BoxDecoration(
                  color: roxoEscuro,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: bordaPainel),
                ),

                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      color: magenta,
                      size: 24,
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            email,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),

                          const SizedBox(height: 4),

                          const Text(
                            'Acesso à galeria completa',
                            style: TextStyle(
                              color: Colors.greenAccent,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    IconButton(
                      tooltip: 'Remover autorização',
                      onPressed:
                          ocupado ||
                              participanteId == null ||
                              participanteId <= 0
                          ? null
                          : () => removerParticipante(participanteId, email),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget painelAdicionarParticipante() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fundoPainel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: bordaPainel),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            children: [
              Icon(Icons.groups, color: Colors.white, size: 23),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Adicionar participante',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 7),

          const Text(
            'Conceda acesso à galeria completa do evento.',
            style: TextStyle(color: lilas, fontSize: 12, height: 1.4),
          ),

          const SizedBox(height: 12),

          TextField(
            controller: emailParticipanteController,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'E-mail do participante',
              hintStyle: const TextStyle(color: lilas, fontSize: 12),
              prefixIcon: const Icon(
                Icons.email_outlined,
                color: lilas,
                size: 20,
              ),
              filled: true,
              fillColor: const Color(0xFF291337),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 14,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: bordaPainel),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: magenta, width: 1.5),
              ),
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: estiloBotaoGaleria(),
              onPressed:
                  adicionandoParticipante ||
                      removendoParticipante ||
                      carregandoParticipantes
                  ? null
                  : adicionarParticipante,
              icon: adicionandoParticipante
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.person_add, size: 18),
              label: const Text(
                'Adicionar participante',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget painelGerarQrCode() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fundoPainel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: bordaPainel),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            children: [
              Icon(Icons.qr_code_2, color: Colors.white, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Gerar QR Code',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 7),

          const Text(
            'Crie um QR Code para acesso à galeria '
            'e envio de fotos do evento.',
            style: TextStyle(color: lilas, fontSize: 12, height: 1.4),
          ),

          const SizedBox(height: 24),

          const Center(
            child: Icon(Icons.qr_code_scanner, size: 34, color: lilas),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: estiloBotaoGaleria(),
              onPressed: gerandoQrCode ? null : gerarQrCodeGaleria,
              icon: gerandoQrCode
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.qr_code, size: 18),
              label: Text(
                gerandoQrCode ? 'Gerando...' : 'Gerar QR Code',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget botaoAdicionarFotos() {
    return Align(
      alignment: Alignment.centerRight,
      child: ElevatedButton.icon(
        style: estiloBotaoGaleria().copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          ),
        ),
        onPressed: enviando ? null : selecionarFotos,
        icon: enviando
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.add_photo_alternate, size: 22),
        label: Text(
          enviando ? 'Enviando fotos...' : 'Adicionar fotos',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget construirGradeFotos() {
    if (carregando) {
      return const Center(child: CircularProgressIndicator(color: magenta));
    }

    if (fotos.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.photo_library_outlined, size: 65, color: lilas),
            SizedBox(height: 12),
            Text(
              'Nenhuma foto encontrada.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Adicione fotos para começar sua galeria.',
              textAlign: TextAlign.center,
              style: TextStyle(color: lilas, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      itemCount: fotos.length,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 190,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1,
      ),
      itemBuilder: (context, index) {
        final foto = Map<String, dynamic>.from(fotos[index]);

        final urlFoto = foto['url_foto']?.toString() ?? '';

        return GestureDetector(
          onTap: () => visualizarFoto(foto),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: fundoPainel,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                urlFoto.isNotEmpty
                    ? Image.network(
                        urlFoto,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Icon(
                              Icons.broken_image,
                              color: lilas,
                              size: 40,
                            ),
                          );
                        },
                      )
                    : const Center(
                        child: Icon(
                          Icons.image_not_supported,
                          color: lilas,
                          size: 40,
                        ),
                      ),

                // BOTÃO DE EXCLUIR FOTO
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      tooltip: 'Excluir foto',
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                      onPressed: excluindoFoto
                          ? null
                          : () {
                              final fotoId = int.tryParse(
                                foto['foto_id'].toString(),
                              );

                              if (fotoId != null && fotoId > 0) {
                                excluirFoto(fotoId);
                              }
                            },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget construirPaineisInferiores() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final telaEstreita = constraints.maxWidth < 350;

        if (telaEstreita) {
          return Column(
            children: [
              painelAdicionarParticipante(),

              const SizedBox(height: 20),

              painelParticipantesAutorizados(),
              const SizedBox(height: 12),
              painelGerarQrCode(),
            ],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 6, child: painelAdicionarParticipante()),
              const SizedBox(width: 10),
              Expanded(flex: 5, child: painelGerarQrCode()),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundoGaleria,

      appBar: AppBar(
        backgroundColor: fundoGaleria,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        surfaceTintColor: Colors.transparent,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.photo_library_outlined, size: 21),
            SizedBox(width: 8),
            Text(
              'Galeria',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Atualizar galeria',
            icon: const Icon(Icons.refresh),
            onPressed: carregarFotos,
          ),
          IconButton(
            tooltip: 'Adicionar fotos',
            icon: const Icon(Icons.add_a_photo),
            onPressed: enviando ? null : selecionarFotos,
          ),
        ],
      ),

      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF240A3B), Color(0xFF190326), Color(0xFF210020)],
          ),
        ),
        child: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final telaLarga = constraints.maxWidth >= 800;

              final paineis = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (telaLarga) ...[
                    botaoAdicionarFotos(),
                    const SizedBox(height: 16),
                  ],

                  construirPaineisInferiores(),

                  const SizedBox(height: 16),

                  painelParticipantesAutorizados(),
                ],
              );

              return Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: telaLarga ? 28 : 12,
                  vertical: 14,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      SizedBox(
                        height: telaLarga ? 350 : 300,
                        child: construirGradeFotos(),
                      ),

                      const SizedBox(height: 16),

                      paineis,
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
