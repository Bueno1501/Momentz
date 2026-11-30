import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'galeria_publica_screen.dart';

class GaleriaAcessoScreen extends StatefulWidget {
  final String tokenGaleria;

  const GaleriaAcessoScreen({super.key, required this.tokenGaleria});

  @override
  State<GaleriaAcessoScreen> createState() => _GaleriaAcessoScreenState();
}

class _GaleriaAcessoScreenState extends State<GaleriaAcessoScreen> {
  static const Color fundo = Color(0xFF1C052E);
  static const Color painel = Color(0xFF382047);
  static const Color borda = Color(0xFF765180);
  static const Color magenta = Color(0xFFE000B8);
  static const Color lilas = Color(0xFFF7E2F5);

  final nomeController = TextEditingController();
  final emailController = TextEditingController();

  final formKey = GlobalKey<FormState>();

  Map<String, dynamic>? evento;

  bool carregando = true;
  bool entrando = false;

  String? erro;

  @override
  void initState() {
    super.initState();
    validarGaleria();
  }

  @override
  void dispose() {
    nomeController.dispose();
    emailController.dispose();
    super.dispose();
  }

  String mensagemErro(Object erro) {
    return erro.toString().replaceFirst('Exception: ', '');
  }

  Future<void> validarGaleria() async {
    if (!mounted) return;

    setState(() {
      carregando = true;
      erro = null;
    });

    try {
      final resposta = await ApiService.validarTokenGaleria(
        widget.tokenGaleria,
      );

      final dadosEvento = Map<String, dynamic>.from(resposta['evento']);

      final sessao = await ApiService.obterSessaoGaleria();

      if (!mounted) return;

      evento = dadosEvento;

      if (sessao != null &&
          sessao['token_galeria'] == widget.tokenGaleria &&
          sessao['evento_id'].toString() ==
              dadosEvento['evento_id'].toString()) {
        try {
          final respostaSessao = await ApiService.consultarSessaoGaleria();

          final usuario = Map<String, dynamic>.from(respostaSessao['usuario']);

          if (usuario['evento_id'].toString() ==
                  dadosEvento['evento_id'].toString() &&
              usuario['galeria_usuario_id'].toString() ==
                  sessao['galeria_usuario_id'].toString()) {
            if (!mounted) return;

            await abrirGaleria(usuario);

            return;
          }
        } catch (_) {
          // Caso a sessão não seja válida,
          // será exibido o formulário de acesso.
        }
      }

      if (!mounted) return;

      setState(() {
        carregando = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erro = mensagemErro(e);
        carregando = false;
      });
    }
  }

  Future<void> acessarGaleria() async {
    if (entrando || carregando) return;

    if (!(formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => entrando = true);

    try {
      final resposta = await ApiService.acessarGaleria(
        tokenGaleria: widget.tokenGaleria,
        nome: nomeController.text.trim(),
        email: emailController.text.trim().toLowerCase(),
      );

      if (!mounted) return;

      if (resposta['evento_id'].toString() != evento?['evento_id'].toString()) {
        await ApiService.limparSessaoGaleria();

        throw Exception('Sessão da galeria incompatível.');
      }

      await abrirGaleria(resposta);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mensagemErro(e)),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => entrando = false);
      }
    }
  }

  Future<void> abrirGaleria(Map<String, dynamic> usuario) async {
    if (!mounted || evento == null) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        settings: RouteSettings(name: '/galeria/acesso/${widget.tokenGaleria}'),
        builder: (_) => GaleriaPublicaScreen(
          tokenGaleria: widget.tokenGaleria,
          evento: evento!,
          usuario: usuario,
        ),
      ),
    );
  }

  InputDecoration decoracao(String titulo, String dica, IconData icone) {
    return InputDecoration(
      labelText: titulo,
      hintText: dica,
      labelStyle: const TextStyle(color: lilas),
      prefixIcon: Icon(icone, color: lilas),
      filled: true,
      fillColor: Colors.white10,

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: borda),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: magenta, width: 2),
      ),

      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );
  }

  Widget logo() {
    return const Column(
      children: [
        Icon(Icons.camera_alt_outlined, size: 74, color: magenta),
        SizedBox(height: 10),
        Text(
          'Momentz',
          style: TextStyle(
            fontSize: 38,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        SizedBox(height: 8),
        Text(
          'Cada momento merece ser lembrado.',
          textAlign: TextAlign.center,
          style: TextStyle(color: lilas, fontSize: 15),
        ),
      ],
    );
  }

  Widget painelErro() {
    return Column(
      children: [
        const Icon(Icons.error_outline, size: 60, color: lilas),

        const SizedBox(height: 20),

        Text(
          erro ?? 'Não foi possível acessar a galeria.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, color: Colors.white),
        ),

        const SizedBox(height: 24),

        OutlinedButton.icon(
          onPressed: validarGaleria,
          icon: const Icon(Icons.refresh),
          label: const Text('Tentar novamente'),
        ),
      ],
    );
  }

  Widget formulario() {
    final descricao = evento?['descricao']?.toString().trim() ?? '';

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Galeria do evento',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),

          if (descricao.isNotEmpty) ...[
            const SizedBox(height: 10),

            Text(
              descricao,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: lilas,
                fontSize: 19,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],

          const SizedBox(height: 14),

          const Text(
            'Compartilhe suas melhores lembranças com a gente.',
            textAlign: TextAlign.center,
            style: TextStyle(color: lilas, fontSize: 15),
          ),

          const SizedBox(height: 28),

          TextFormField(
            controller: nomeController,
            enabled: !entrando,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: decoracao(
              'Seu nome',
              'Digite seu nome',
              Icons.person_outline,
            ),
            validator: (valor) {
              if (valor == null ||
                  valor.trim().isEmpty ||
                  valor.trim().length > 80) {
                return 'Informe um nome válido.';
              }

              return null;
            },
          ),

          const SizedBox(height: 10),

          TextFormField(
            controller: emailController,
            enabled: !entrando,
            maxLength: 100,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => acessarGaleria(),

            decoration: decoracao(
              'Seu e-mail',
              'Digite seu e-mail',
              Icons.email_outlined,
            ),

            validator: (valor) {
              final email = valor?.trim() ?? '';

              if (email.length > 100 ||
                  !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                return 'Informe um e-mail válido.';
              }

              return null;
            },
          ),

          const SizedBox(height: 20),

          ElevatedButton.icon(
            onPressed: entrando ? null : acessarGaleria,

            style: ElevatedButton.styleFrom(
              backgroundColor: magenta,
              minimumSize: const Size(0, 58),
              foregroundColor: Colors.white,
            ),

            icon: entrando
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.photo_library_outlined),

            label: Text(
              entrando ? 'Acessando...' : 'Acessar galeria',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),

          const SizedBox(height: 22),

          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline, size: 15, color: lilas),
              SizedBox(width: 7),
              Text(
                'Acesso exclusivo à galeria',
                style: TextStyle(color: lilas, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fundo,
      body: Container(
        width: double.infinity,
        height: double.infinity,

        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF250938), Color(0xFF14031F), Color(0xFF390832)],
          ),
        ),

        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 470),
                child: Column(
                  children: [
                    logo(),

                    const SizedBox(height: 32),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(26),

                      decoration: BoxDecoration(
                        color: painel,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: borda),
                      ),

                      child: carregando
                          ? const Padding(
                              padding: EdgeInsets.all(30),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: magenta,
                                ),
                              ),
                            )
                          : erro != null
                          ? painelErro()
                          : formulario(),
                    ),

                    const SizedBox(height: 28),

                    const Text(
                      'Momentz • Memórias que ficam',
                      style: TextStyle(color: lilas, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
