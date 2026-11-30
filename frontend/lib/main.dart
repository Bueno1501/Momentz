import 'package:flutter/material.dart';
import 'package:frontend/screens/convite_screen.dart';
import 'package:frontend/screens/tipo_acesso_screen.dart';
import 'package:frontend/screens/galeria_acesso_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  Route<dynamic> gerarRota(RouteSettings settings) {
    final uri = Uri.parse(settings.name ?? '/');
    final segmentos = uri.pathSegments;

    // ========================================================
    // ACESSO PÚBLICO AO CONVITE
    // ========================================================

    if (segmentos.length == 2 && segmentos[0] == 'convite') {
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => ConviteScreen(token: segmentos[1]),
      );
    }

    // ========================================================
    // ACESSO PÚBLICO À GALERIA
    // ========================================================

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
