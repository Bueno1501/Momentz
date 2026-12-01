import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:frontend/screens/convite_screen.dart';
import 'package:frontend/screens/tipo_acesso_screen.dart';
import 'package:frontend/screens/galeria_acesso_screen.dart';
import 'package:frontend/screens/evento_convidado_screen.dart';
import 'package:frontend/screens/presentes_convidado_screen.dart';

import 'package:frontend/services/api_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic>? eventoRetorno;

  if (kIsWeb && Uri.base.path == '/') {
    try {
      final possuiRetorno = await ApiService.possuiRetornoCheckout();

      if (possuiRetorno) {
        final evento = await ApiService.recuperarContextoCheckout();

        if (evento != null) {
          // Validar a sessão com o backend.
          // O ApiService também tenta renovar o token,
          // caso o access token tenha expirado.

          await ApiService.buscarPresentesConvidado();

          final contextoAtual = await ApiService.recuperarContextoCheckout();

          if (contextoAtual != null) {
            eventoRetorno = contextoAtual;
          }
        }
      }

      await ApiService.limparRetornoCheckout();
    } catch (erro) {
      debugPrint('Não foi possível recuperar o checkout.');

      eventoRetorno = null;
    }
  }

  runApp(MyApp(eventoRetorno: eventoRetorno));
}

class MyApp extends StatelessWidget {
  final Map<String, dynamic>? eventoRetorno;

  const MyApp({super.key, this.eventoRetorno});

  Route<dynamic> gerarRota(RouteSettings settings) {
    final uri = Uri.parse(settings.name ?? '/');
    final segmentos = uri.pathSegments;

    if (segmentos.length == 2 && segmentos[0] == 'convite') {
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => ConviteScreen(token: segmentos[1]),
      );
    }

    if (segmentos.length == 3 &&
        segmentos[0] == 'galeria' &&
        segmentos[1] == 'acesso') {
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => GaleriaAcessoScreen(tokenGaleria: segmentos[2]),
      );
    }

    return MaterialPageRoute(
      settings: settings,
      builder: (_) => const TipoAcessoScreen(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      initialRoute: Uri.base.path,

      onGenerateRoute: gerarRota,

      onGenerateInitialRoutes: (rotaInicial) {
        final evento = eventoRetorno;

        if (evento != null && rotaInicial == '/') {
          return [
            gerarRota(const RouteSettings(name: '/')),

            MaterialPageRoute<dynamic>(
              settings: const RouteSettings(name: '/evento-convidado'),
              builder: (_) => EventoConvidadoScreen(evento: evento),
            ),

            MaterialPageRoute<dynamic>(
              settings: const RouteSettings(name: '/presentes-convidado'),
              builder: (_) => const PresentesConvidadoScreen(),
            ),
          ];
        }

        return [gerarRota(RouteSettings(name: rotaInicial))];
      },

      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,

        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.transparent,
        ),

        scaffoldBackgroundColor: const Color(0xFF1A0933),

        primaryColor: const Color(0xFF8E24AA),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF9C27B0),
            foregroundColor: Colors.white,
            minimumSize: const Size(250, 55),
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),

        cardTheme: CardThemeData(
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),

        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white10,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        ),
      ),

      title: 'Momentz',
    );
  }
}
