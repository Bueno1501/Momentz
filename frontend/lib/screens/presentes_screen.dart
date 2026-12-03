import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frontend/services/api_service.dart';
import 'package:currency_text_input_formatter/currency_text_input_formatter.dart';
import 'package:intl/intl.dart';

class PresentesScreen extends StatefulWidget {
  final int eventoId;

  const PresentesScreen({super.key, required this.eventoId});

  @override
  State<PresentesScreen> createState() => _PresentesScreenState();
}

class _PresentesScreenState extends State<PresentesScreen> {
  static const Color roxo = Color(0xFF26002F);
  static const Color roxoClaro = Color(0xFF4B075B);
  static const Color magenta = Color(0xFFE900C5);
  static const Color rosa = Color(0xFFFF42DA);
  static const Color branco = Color(0xFFFFF4FF);

  List<dynamic> presentes = [];

  int abaSelecionada = 0;
  bool carregando = true;
  bool erroCarregamento = false;

  static const Map<String, IconData> iconesPresentes = {
    'card_giftcard': Icons.card_giftcard,
    'cooking_pot': Icons.soup_kitchen,
    'blender': Icons.blender,
    'shopping_bag': Icons.shopping_bag,
    'restaurant': Icons.restaurant,
    'dinner_dining': Icons.dinner_dining,
    'coffee': Icons.coffee,
    'bed': Icons.bed,
    'chair': Icons.chair,
    'kitchen': Icons.kitchen,
    'local_laundry_service': Icons.local_laundry_service,
    'tv': Icons.tv,
    'smartphone': Icons.smartphone,
    'weekend': Icons.weekend,
    'light': Icons.light,
    'home': Icons.home,
    'favorite': Icons.favorite,
    'celebration': Icons.celebration,
  };

  @override
  void initState() {
    super.initState();
    carregarPresentes();
  }

  // ============================================================
  // CARREGAR PRESENTES
  // ============================================================

  Future<void> carregarPresentes() async {
    if (mounted) {
      setState(() {
        carregando = true;
        erroCarregamento = false;
      });
    }

    try {
      final lista = await ApiService.buscarPresentes(widget.eventoId);

      if (!mounted) return;

      setState(() {
        presentes = lista;
        carregando = false;
      });
    } catch (erro) {
      if (!mounted) return;

      setState(() {
        carregando = false;
        erroCarregamento = true;
      });

      mostrarMensagem('Não foi possível carregar os presentes.');
    }
  }

  // ============================================================
  // FILTROS
  // ============================================================

  List<dynamic> get presentesMomentz {
    return presentes.where((p) => p['tipo_presente'] == 'MOMENTZ').toList();
  }

  List<dynamic> get listasExternas {
    return presentes
        .where((p) => p['tipo_presente'] == 'LISTA_EXTERNA')
        .toList();
  }

  List<dynamic> get presentesExibidos {
    return abaSelecionada == 0 ? presentesMomentz : listasExternas;
  }

  // ============================================================
  // MENSAGENS
  // ============================================================

  void mostrarMensagem(String mensagem) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mensagem,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: roxoClaro,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  String formatarValor(dynamic valor) {
    if (valor == null) return '';

    final numero = double.tryParse(valor.toString()) ?? 0;

    return NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
      decimalDigits: 2,
    ).format(numero);
  }

  Future<bool?> verificarMercadoPago() async {
    try {
      final resposta = await ApiService.verificarStatusMercadoPago();

      return resposta['conectado'] == true &&
          resposta['conta_validada'] == true;
    } catch (erro) {
      mostrarMensagem(
        'Não foi possível verificar sua conta Mercado Pago. '
        'Tente novamente.',
      );
      return null;
    }
  }

  Future<void> iniciarConexaoMercadoPago() async {
    try {
      final url = await ApiService.conectarMercadoPago();
      final uri = Uri.parse(url);

      final abriu = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: kIsWeb ? '_self' : null,
      );

      if (!abriu) {
        throw Exception('Não foi possível abrir o Mercado Pago.');
      }
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(erro.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> mostrarDialogoConectarMercadoPago() async {
    await showDialog<void>(
      context: context,
      builder: (contextoDialogo) {
        return AlertDialog(
          backgroundColor: const Color(0xFF26002F),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: Color(0xFFE900C5), width: 1.2),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: Color(0xFFE900C5),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Conectar Mercado Pago',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                  ),
                ),
              ),
            ],
          ),
          content: const Text(
            'Para cadastrar presentes com contribuições financeiras '
            'pelo MOMENTZ, conecte sua conta Mercado Pago.\n\n'
            'Os pagamentos dos convidados serão destinados à '
            'conta que você autorizar.',
            style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.5),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(contextoDialogo),
              child: const Text(
                'Agora não',
                style: TextStyle(color: Colors.white70),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(contextoDialogo);
                iniciarConexaoMercadoPago();
              },
              icon: const Icon(Icons.open_in_new),
              label: const Text('Conectar'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE900C5),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<bool> salvarPresente({
    required String nome,
    required String descricao,
    required String valor,
    required String link,
    required String tipo,
    required String icone,
    int? presenteId,
  }) async {
    final nomeLimpo = nome.trim();

    if (nomeLimpo.isEmpty) {
      mostrarMensagem('Informe o nome do presente.');
      return false;
    }

    double? valorNumerico;

    if (tipo == 'MOMENTZ') {
      final valorLimpo = valor
          .replaceAll('R\$', '')
          .replaceAll(' ', '')
          .replaceAll('.', '')
          .replaceAll(',', '.');

      valorNumerico = double.tryParse(valorLimpo);

      if (valorNumerico == null ||
          !valorNumerico.isFinite ||
          valorNumerico <= 0) {
        mostrarMensagem('Informe um valor válido.');
        return false;
      }

      final conectado = await verificarMercadoPago();

      if (conectado == null) {
        return false;
      }

      if (conectado == false) {
        if (!mounted) return false;

        await mostrarDialogoConectarMercadoPago();
        return false;
      }
    } else {
      if (link.trim().isEmpty) {
        mostrarMensagem('Informe o link da lista externa.');
        return false;
      }

      final uri = Uri.tryParse(link.trim());

      if (uri == null ||
          !['http', 'https'].contains(uri.scheme) ||
          uri.host.isEmpty) {
        mostrarMensagem('Informe um link válido.');
        return false;
      }
    }

    try {
      final Map<String, dynamic> resposta;

      if (presenteId == null) {
        resposta = await ApiService.cadastrarPresente(
          nomePresente: nomeLimpo,
          descricao: descricao.trim(),
          valor: valorNumerico,
          linkLoja: link.trim(),
          statusProduto: 'DISPONIVEL',
          eventoId: widget.eventoId,
          tipoPresente: tipo,
          icone: icone,
        );
      } else {
        resposta = await ApiService.editarPresente(
          presenteId: presenteId,
          nomePresente: nomeLimpo,
          descricao: descricao.trim(),
          valor: valorNumerico,
          linkLoja: link.trim(),
          statusProduto: 'DISPONIVEL',
          tipoPresente: tipo,
          icone: icone,
        );
      }

      if (resposta.containsKey('erro')) {
        mostrarMensagem(resposta['erro'].toString());
        return false;
      }

      mostrarMensagem(resposta['mensagem'] ?? 'Presente salvo com sucesso.');

      await carregarPresentes();

      return true;
    } catch (erro) {
      debugPrint('Erro ao salvar presente: $erro');
      mostrarMensagem('Não foi possível salvar o presente.');
      return false;
    }
  }

  // ============================================================
  // ABRIR FORMULÁRIO
  // ============================================================

  Future<void> abrirFormulario({
    Map<String, dynamic>? presente,
    String? tipoInicial,
  }) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FormularioPresenteDialog(
        presente: presente,
        tipoInicial: tipoInicial,
        onSalvar: salvarPresente,
      ),
    );
  }

  Future<void> excluirPresente(int presenteId) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Excluir presente'),
          content: const Text('Tem certeza que deseja excluir este presente?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Excluir', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    if (confirmar != true) return;

    try {
      final resposta = await ApiService.excluirPresente(presenteId);

      if (resposta.containsKey('erro')) {
        mostrarMensagem(resposta['erro'].toString());
        return;
      }

      mostrarMensagem(resposta['mensagem'] ?? 'Presente excluído.');

      await carregarPresentes();
    } catch (erro) {
      mostrarMensagem('Não foi possível excluir o presente.');
    }
  }

  Future<void> abrirContribuicoes(int presenteId) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => _ContribuicoesPresenteDialog(
        eventoId: widget.eventoId,
        presenteId: presenteId,
      ),
    );
  }

  Widget construirCard(Map<String, dynamic> presente) {
    final nome = presente['nome_presente']?.toString() ?? '';
    final valor = presente['valor'];

    final iconeNome = presente['icone']?.toString() ?? 'card_giftcard';

    final icone = iconesPresentes[iconeNome] ?? Icons.card_giftcard;

    final presenteId = int.tryParse(presente['presente_id'].toString());

    final ehMomentz = presente['tipo_presente'] == 'MOMENTZ';

    return Container(
      decoration: BoxDecoration(
        color: branco,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: rosa.withValues(alpha: 0.16),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: ehMomentz ? 4 : 5,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFF8D7F2), Color(0xFFE9B9E8)],
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Center(child: Icon(icone, size: 65, color: roxoClaro)),
            ),
          ),
          Expanded(
            flex: ehMomentz ? 6 : 4,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 8, 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: roxo,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    presente['tipo_presente'] == 'MOMENTZ'
                        ? formatarValor(valor)
                        : 'Lista externa',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: roxo, fontSize: 14),
                  ),
                  if (ehMomentz && presenteId != null) ...[
                    const SizedBox(height: 8),

                    SizedBox(
                      width: double.infinity,
                      height: 38,
                      child: ElevatedButton(
                        onPressed: () {
                          abrirContribuicoes(presenteId);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: roxoClaro,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.volunteer_activism_outlined, size: 17),
                            SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'Ver contribuições',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: presente['status_produto'] == 'DISPONIVEL'
                                ? const Color(0xFFD4F5C8)
                                : Colors.orange.shade100,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.check_circle,
                                color:
                                    presente['status_produto'] == 'DISPONIVEL'
                                    ? Colors.green.shade800
                                    : Colors.orange.shade800,
                                size: 15,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  presente['status_produto'] == 'DISPONIVEL'
                                      ? 'Disponível'
                                      : presente['status_produto']
                                                ?.toString() ??
                                            'Indisponível',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: roxo,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert, color: roxo),
                        onSelected: (opcao) {
                          if (opcao == 'editar') {
                            abrirFormulario(
                              presente: Map<String, dynamic>.from(presente),
                            );
                          }

                          if (opcao == 'excluir' && presenteId != null) {
                            excluirPresente(presenteId);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'editar',
                            child: Row(
                              children: [
                                Icon(Icons.edit, size: 19),
                                SizedBox(width: 9),
                                Text('Editar'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'excluir',
                            child: Row(
                              children: [
                                Icon(Icons.delete, color: Colors.red, size: 19),
                                SizedBox(width: 9),
                                Text('Excluir'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BOTÃO ADICIONAR
  // ============================================================

  Widget botaoAdicionar() {
    return SizedBox(
      width: double.infinity,
      height: 62,
      child: ElevatedButton.icon(
        onPressed: () {
          abrirFormulario(
            tipoInicial: abaSelecionada == 0 ? 'MOMENTZ' : 'LISTA_EXTERNA',
          );
        },
        icon: const Icon(Icons.add, size: 30),
        label: const Text(
          'Adicionar presente',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: magenta,
          foregroundColor: Colors.white,
          elevation: 8,
          shadowColor: rosa,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BANNER
  // ============================================================

  Widget construirBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF390047), Color(0xFF750078), Color(0xFF31003B)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: rosa.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [rosa, Color(0xFF9200A5)]),
              borderRadius: BorderRadius.all(Radius.circular(22)),
            ),
            child: const Icon(
              Icons.card_giftcard,
              color: Colors.white,
              size: 48,
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Presentes',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Organize os presentes do seu evento.',
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CARDS DE MODALIDADE
  // ============================================================

  Widget construirAtalho({
    required String titulo,
    required String descricao,
    required IconData icone,
    required int aba,
  }) {
    return InkWell(
      onTap: () {
        setState(() {
          abaSelecionada = aba;
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: branco,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Row(
          children: [
            Container(
              width: 65,
              height: 65,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [rosa, Color(0xFF9500A7)]),
                borderRadius: BorderRadius.all(Radius.circular(17)),
              ),
              child: Icon(icone, color: Colors.white, size: 36),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      color: roxo,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    descricao,
                    style: const TextStyle(color: roxo, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ABAS
  // ============================================================

  Widget construirAbas() {
    return Container(
      height: 76,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        border: Border.all(color: magenta, width: 2),
        borderRadius: BorderRadius.circular(45),
        color: roxoClaro.withValues(alpha: 0.35),
      ),
      child: Row(
        children: [
          construirAba(
            titulo: 'Meus Presentes (${presentesMomentz.length})',
            icone: Icons.card_giftcard,
            indice: 0,
          ),
          construirAba(
            titulo: 'Listas Externas (${listasExternas.length})',
            icone: Icons.open_in_new,
            indice: 1,
          ),
        ],
      ),
    );
  }

  Widget construirAba({
    required String titulo,
    required IconData icone,
    required int indice,
  }) {
    final selecionada = abaSelecionada == indice;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            abaSelecionada = indice;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            gradient: selecionada
                ? const LinearGradient(colors: [rosa, Color(0xFFB900A7)])
                : null,
            color: selecionada ? null : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(38),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icone, color: Colors.white, size: 23),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  titulo,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.1,
                    fontWeight: selecionada ? FontWeight.bold : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // GRADE RESPONSIVA
  // ============================================================

  Widget construirGrade() {
    if (presentesExibidos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 45),
        child: Column(
          children: [
            Icon(
              abaSelecionada == 0 ? Icons.card_giftcard : Icons.open_in_new,
              size: 55,
              color: rosa,
            ),
            const SizedBox(height: 12),
            const Text(
              'Nenhum presente cadastrado ainda.',
              style: TextStyle(color: Colors.white, fontSize: 15),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final largura = constraints.maxWidth;

        final colunas = largura >= 1050
            ? 4
            : largura >= 650
            ? 3
            : largura >= 390
            ? 2
            : 1;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: presentesExibidos.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: colunas,
            crossAxisSpacing: 12,
            mainAxisSpacing: 14,
            childAspectRatio: colunas == 1 ? 1.5 : 0.78,
            mainAxisExtent: abaSelecionada == 0
                ? (colunas == 1 ? 280.0 : 310.0)
                : null,
          ),
          itemBuilder: (context, index) {
            return construirCard(
              Map<String, dynamic>.from(presentesExibidos[index]),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: roxo,
      appBar: AppBar(
        backgroundColor: magenta,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.camera_alt_outlined, color: Color(0xFFF0C8FF), size: 32),
            SizedBox(width: 10),
            Text(
              'MOMENTZ',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bool mobile = constraints.maxWidth < 600;

          final String imagemFundo = mobile
              ? 'assets/images/fundo_presentes_mobile.png'
              : 'assets/images/fundo_presentes_desktop.png';

          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                imagemFundo,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (context, error, stackTrace) {
                  return const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFF27002F),
                          Color(0xFF43004E),
                          Color(0xFF200027),
                        ],
                      ),
                    ),
                  );
                },
              ),
              Container(color: roxo.withValues(alpha: 0.30)),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1250),
                  child: RefreshIndicator(
                    color: magenta,
                    onRefresh: carregarPresentes,
                    child: ListView(
                      padding: EdgeInsets.all(mobile ? 13 : 20),
                      children: [
                        construirBanner(),
                        const SizedBox(height: 22),
                        construirAtalho(
                          titulo: 'Presentes pelo MOMENTZ',
                          descricao:
                              'Cadastre presentes com recebimento de pagamentos via Mercado Pago.',
                          icone: Icons.card_giftcard,
                          aba: 0,
                        ),
                        const SizedBox(height: 14),
                        construirAtalho(
                          titulo: 'Listas externas',
                          descricao:
                              'Adicione listas da Amazon, Magalu e outras lojas.',
                          icone: Icons.open_in_new,
                          aba: 1,
                        ),
                        const SizedBox(height: 25),
                        construirAbas(),
                        const SizedBox(height: 20),
                        if (carregando)
                          const Padding(
                            padding: EdgeInsets.all(40),
                            child: Center(
                              child: CircularProgressIndicator(color: rosa),
                            ),
                          )
                        else if (erroCarregamento)
                          Center(
                            child: Column(
                              children: [
                                const Text(
                                  'Não foi possível carregar os presentes.',
                                  style: TextStyle(color: Colors.white),
                                ),
                                TextButton(
                                  onPressed: carregarPresentes,
                                  child: const Text(
                                    'Tentar novamente',
                                    style: TextStyle(color: rosa),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          construirGrade(),
                        const SizedBox(height: 25),
                        botaoAdicionar(),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FormularioPresenteDialog extends StatefulWidget {
  final Map<String, dynamic>? presente;
  final String? tipoInicial;

  final Future<bool> Function({
    required String nome,
    required String descricao,
    required String valor,
    required String link,
    required String tipo,
    required String icone,
    int? presenteId,
  })
  onSalvar;

  const _FormularioPresenteDialog({
    required this.onSalvar,
    this.presente,
    this.tipoInicial,
  });

  @override
  State<_FormularioPresenteDialog> createState() =>
      _FormularioPresenteDialogState();
}

class _FormularioPresenteDialogState extends State<_FormularioPresenteDialog> {
  static const Color roxo = Color(0xFF26002F);
  static const Color roxoClaro = Color(0xFF4B075B);
  static const Color magenta = Color(0xFFE900C5);
  static const Color rosa = Color(0xFFFF42DA);
  static const Color branco = Color(0xFFFFF4FF);

  late final TextEditingController nomeController;
  late final TextEditingController descricaoController;
  late final TextEditingController valorController;
  late final TextEditingController linkController;

  late String tipo;
  late String icone;

  bool salvando = false;

  final valorFormatter = CurrencyTextInputFormatter.currency(
    locale: 'pt_BR',
    decimalDigits: 2,
    symbol: 'R\$',
    enableNegative: false,
  );

  static const Map<String, IconData> iconesPresentes =
      _PresentesScreenState.iconesPresentes;

  @override
  void initState() {
    super.initState();

    final presente = widget.presente;

    nomeController = TextEditingController(
      text: presente?['nome_presente']?.toString() ?? '',
    );

    descricaoController = TextEditingController(
      text: presente?['descricao']?.toString() ?? '',
    );

    final valorAtual = double.tryParse(presente?['valor']?.toString() ?? '');

    valorController = TextEditingController(
      text: valorAtual == null ? '' : valorFormatter.formatDouble(valorAtual),
    );

    linkController = TextEditingController(
      text: presente?['link_loja']?.toString() ?? '',
    );

    tipo = presente?['tipo_presente'] ?? widget.tipoInicial ?? 'MOMENTZ';

    icone = presente?['icone'] ?? 'card_giftcard';
  }

  // Os controllers são descartados somente quando o diálogo
  // realmente é removido da árvore de widgets.

  @override
  void dispose() {
    nomeController.dispose();
    descricaoController.dispose();
    valorController.dispose();
    linkController.dispose();
    super.dispose();
  }

  Future<void> salvar() async {
    if (salvando) return;

    setState(() {
      salvando = true;
    });

    final sucesso = await widget.onSalvar(
      nome: nomeController.text,
      descricao: descricaoController.text,
      valor: valorController.text,
      link: linkController.text,
      tipo: tipo,
      icone: icone,
      presenteId: widget.presente == null
          ? null
          : int.tryParse(widget.presente!['presente_id'].toString()),
    );

    if (!mounted) return;

    setState(() {
      salvando = false;
    });

    if (sucesso && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Widget campo({
    required TextEditingController controller,
    required String label,
    required IconData iconeCampo,
    required bool mobile,
    TextInputType teclado = TextInputType.text,
    int maxLines = 1,
    List<TextInputFormatter>? formatters,
  }) {
    return TextField(
      controller: controller,
      keyboardType: teclado,
      maxLines: maxLines,
      inputFormatters: formatters,
      style: TextStyle(color: roxo, fontSize: mobile ? 14 : 16),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(iconeCampo, color: magenta, size: mobile ? 20 : 24),
        labelStyle: TextStyle(color: roxoClaro, fontSize: mobile ? 13 : 15),
        isDense: mobile,
        contentPadding: EdgeInsets.symmetric(
          horizontal: 13,
          vertical: mobile ? 12 : 17,
        ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: roxo.withValues(alpha: 0.18)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: magenta, width: 2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 600;
    final presente = widget.presente;
    final espacamento = mobile ? 11.0 : 14.0;

    return Dialog(
      backgroundColor: branco,
      insetPadding: EdgeInsets.all(mobile ? 12 : 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(mobile ? 17 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      presente == null
                          ? 'Adicionar presente'
                          : 'Editar presente',
                      style: TextStyle(
                        color: roxo,
                        fontSize: mobile ? 19 : 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: mobile
                        ? VisualDensity.compact
                        : VisualDensity.standard,
                    onPressed: salvando
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close, color: roxo),
                  ),
                ],
              ),

              SizedBox(height: mobile ? 12 : 20),

              Text(
                'Tipo de presente',
                style: TextStyle(
                  color: roxo,
                  fontWeight: FontWeight.bold,
                  fontSize: mobile ? 13 : 15,
                ),
              ),

              const SizedBox(height: 8),

              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(
                      'MOMENTZ',
                      style: TextStyle(fontSize: mobile ? 12 : 14),
                    ),
                    selected: tipo == 'MOMENTZ',
                    selectedColor: rosa,
                    visualDensity: mobile
                        ? VisualDensity.compact
                        : VisualDensity.standard,
                    onSelected: presente != null || salvando
                        ? null
                        : (selecionado) {
                            if (selecionado) {
                              setState(() {
                                tipo = 'MOMENTZ';
                              });
                            }
                          },
                  ),
                  ChoiceChip(
                    label: Text(
                      'Lista externa',
                      style: TextStyle(fontSize: mobile ? 12 : 14),
                    ),
                    selected: tipo == 'LISTA_EXTERNA',
                    selectedColor: rosa,
                    visualDensity: mobile
                        ? VisualDensity.compact
                        : VisualDensity.standard,
                    onSelected: presente != null || salvando
                        ? null
                        : (selecionado) {
                            if (selecionado) {
                              setState(() {
                                tipo = 'LISTA_EXTERNA';
                              });
                            }
                          },
                  ),
                ],
              ),

              SizedBox(height: espacamento),

              campo(
                controller: nomeController,
                label: 'Nome do presente',
                iconeCampo: Icons.card_giftcard,
                mobile: mobile,
              ),

              SizedBox(height: espacamento),

              campo(
                controller: descricaoController,
                label: 'Descrição',
                iconeCampo: Icons.description,
                mobile: mobile,
                maxLines: 2,
              ),

              SizedBox(height: espacamento),

              if (tipo == 'MOMENTZ')
                campo(
                  controller: valorController,
                  label: 'Valor do presente',
                  iconeCampo: Icons.attach_money,
                  mobile: mobile,
                  teclado: TextInputType.number,
                  formatters: [valorFormatter],
                ),

              if (tipo == 'LISTA_EXTERNA')
                campo(
                  controller: linkController,
                  label: 'Link da lista externa',
                  iconeCampo: Icons.link,
                  mobile: mobile,
                  teclado: TextInputType.url,
                ),

              SizedBox(height: mobile ? 15 : 20),

              Text(
                'Escolha um ícone',
                style: TextStyle(
                  color: roxo,
                  fontWeight: FontWeight.bold,
                  fontSize: mobile ? 14 : 16,
                ),
              ),

              const SizedBox(height: 10),

              Wrap(
                spacing: mobile ? 8 : 10,
                runSpacing: mobile ? 8 : 10,
                children: iconesPresentes.entries.map((item) {
                  final selecionado = icone == item.key;
                  final tamanho = mobile ? 44.0 : 52.0;

                  return InkWell(
                    onTap: salvando
                        ? null
                        : () {
                            setState(() {
                              icone = item.key;
                            });
                          },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: tamanho,
                      height: tamanho,
                      decoration: BoxDecoration(
                        color: selecionado
                            ? magenta
                            : roxo.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selecionado
                              ? magenta
                              : roxo.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Icon(
                        item.value,
                        color: selecionado ? Colors.white : roxo,
                        size: mobile ? 22 : 26,
                      ),
                    ),
                  );
                }).toList(),
              ),

              SizedBox(height: mobile ? 20 : 28),

              SizedBox(
                width: double.infinity,
                height: mobile ? 46 : 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: magenta,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: salvando ? null : salvar,
                  child: salvando
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          presente == null
                              ? 'Cadastrar presente'
                              : 'Salvar alterações',
                          style: TextStyle(
                            fontSize: mobile ? 14 : 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContribuicoesPresenteDialog extends StatefulWidget {
  final int eventoId;
  final int presenteId;

  const _ContribuicoesPresenteDialog({
    required this.eventoId,
    required this.presenteId,
  });

  @override
  State<_ContribuicoesPresenteDialog> createState() =>
      _ContribuicoesPresenteDialogState();
}

class _ContribuicoesPresenteDialogState
    extends State<_ContribuicoesPresenteDialog> {
  static const Color roxo = Color(0xFF26002F);
  static const Color roxoClaro = Color(0xFF4B075B);
  static const Color magenta = Color(0xFFE900C5);
  static const Color rosa = Color(0xFFFF42DA);
  static const Color branco = Color(0xFFFFF4FF);

  late Future<Map<String, dynamic>> consulta;

  @override
  void initState() {
    super.initState();

    consulta = buscarContribuicoes();
  }

  Future<Map<String, dynamic>> buscarContribuicoes() {
    return ApiService.buscarContribuicoesPresente(
      eventoId: widget.eventoId,
      presenteId: widget.presenteId,
    );
  }

  void atualizarContribuicoes() {
    setState(() {
      consulta = buscarContribuicoes();
    });
  }

  String formatarValor(dynamic valor) {
    final numero = double.tryParse(valor?.toString() ?? '');

    if (numero == null || !numero.isFinite) {
      return 'Valor indisponível';
    }

    return NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
      decimalDigits: 2,
    ).format(numero);
  }

  String formatarData(dynamic valor) {
    if (valor == null) {
      return 'Data não informada';
    }

    final data = DateTime.tryParse(valor.toString());

    if (data == null) {
      return 'Data não informada';
    }

    return DateFormat('dd/MM/yyyy').format(data.toLocal());
  }

  Widget construirResumo({
    required String titulo,
    required String valor,
    required IconData icone,
    Color corValor = Colors.white,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: roxoClaro,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: rosa.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, color: rosa, size: 25),

          const SizedBox(height: 10),

          Text(
            titulo,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),

          const SizedBox(height: 6),

          Text(
            valor,
            style: TextStyle(
              color: corValor,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget construirContribuicao(Map<String, dynamic> contribuicao) {
    final nome =
        contribuicao['nome_convidado']?.toString() ??
        'Convidado não identificado';

    final mensagem = contribuicao['mensagem']?.toString().trim() ?? '';

    final valor = formatarValor(contribuicao['valor_pagamento']);

    final data = formatarData(contribuicao['criado_em']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF391345),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: rosa.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.person_outline, color: rosa, size: 24),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nome,
                      style: const TextStyle(
                        color: branco,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      'Registrado em $data',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Flexible(
                child: Text(
                  valor,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: Color(0xFF83E6A5),
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              const Icon(
                Icons.check_circle,
                color: Color(0xFF83E6A5),
                size: 15,
              ),

              const SizedBox(width: 5),

              const Text(
                'Pagamento aprovado',
                style: TextStyle(
                  color: Color(0xFF83E6A5),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          if (mensagem.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: rosa.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.chat_bubble_outline, color: rosa, size: 19),

                  const SizedBox(width: 9),

                  Expanded(
                    child: Text(
                      mensagem,
                      style: const TextStyle(
                        color: branco,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            const Text(
              'Não deixou recado.',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
            ),
        ],
      ),
    );
  }

  Widget construirEstadoVazio() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 35),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.volunteer_activism_outlined, color: rosa, size: 55),

            SizedBox(height: 15),

            Text(
              'Nenhuma contribuição recebida',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: branco,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),

            SizedBox(height: 8),

            Text(
              'Os pagamentos aprovados e os recados '
              'dos convidados aparecerão aqui.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white60,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget construirConteudo(Map<String, dynamic> dados) {
    final contribuicoes = dados['contribuicoes'] as List<dynamic>;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 5, 20, 20),
      children: [
        Text(
          dados['nome_presente']?.toString() ?? 'Presente',
          style: const TextStyle(
            color: branco,
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 5),

        Text(
          'Valor do presente: '
          '${formatarValor(dados['valor_presente'])}',
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),

        const SizedBox(height: 20),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: construirResumo(
                titulo: 'Total bruto recebido',
                valor: formatarValor(dados['total_recebido']),
                icone: Icons.account_balance_wallet_outlined,
                corValor: const Color(0xFF83E6A5),
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: construirResumo(
                titulo: 'Contribuições',
                valor: dados['quantidade_contribuicoes']?.toString() ?? '0',
                icone: Icons.volunteer_activism_outlined,
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        const Text(
          'Valores brutos, sem desconto das taxas do Mercado Pago.',
          style: TextStyle(color: Colors.white54, fontSize: 11),
        ),

        const SizedBox(height: 24),

        const Row(
          children: [
            Icon(Icons.chat_bubble_outline, color: rosa, size: 22),

            SizedBox(width: 9),

            Expanded(
              child: Text(
                'Contribuições e recados',
                style: TextStyle(
                  color: branco,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 15),

        if (contribuicoes.isEmpty)
          construirEstadoVazio()
        else
          ...contribuicoes.map(
            (item) =>
                construirContribuicao(Map<String, dynamic>.from(item as Map)),
          ),
      ],
    );
  }

  Widget construirErro() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: rosa, size: 50),

            const SizedBox(height: 15),

            const Text(
              'Não foi possível carregar as contribuições.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: branco,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            const Text(
              'Verifique sua conexão ou sessão e tente novamente.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: atualizarContribuicoes,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
              style: ElevatedButton.styleFrom(
                backgroundColor: magenta,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tamanho = MediaQuery.sizeOf(context);

    return Dialog(
      backgroundColor: roxo,
      insetPadding: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: rosa.withValues(alpha: 0.45)),
      ),
      child: SizedBox(
        width: 560,
        height: tamanho.height * 0.85,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 15, 8, 10),
              child: Row(
                children: [
                  const Icon(Icons.card_giftcard, color: rosa, size: 26),

                  const SizedBox(width: 10),

                  const Expanded(
                    child: Text(
                      'Contribuições recebidas',
                      style: TextStyle(
                        color: branco,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  IconButton(
                    tooltip: 'Atualizar contribuições',
                    onPressed: atualizarContribuicoes,
                    icon: const Icon(Icons.refresh, color: rosa),
                  ),

                  IconButton(
                    tooltip: 'Fechar',
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),

            Divider(color: Colors.white.withValues(alpha: 0.12)),

            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: consulta,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: CircularProgressIndicator(color: rosa),
                    );
                  }

                  if (snapshot.hasError || !snapshot.hasData) {
                    return construirErro();
                  }

                  return construirConteudo(snapshot.data!);
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: magenta,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: const Text(
                    'Fechar',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
