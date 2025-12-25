import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:random_text_reveal/random_text_reveal.dart';
import 'package:vayu_rakshak/route/app_routes.dart';
import 'package:vayu_rakshak/utils/colors.dart';
import 'package:vayu_rakshak/utils/strings.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [darkRed, lightRed],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        alignment: Alignment.center,
        child: RandomTextReveal(
          text: appName,
          shouldPlayOnStart: true,
          duration: const Duration(seconds: 1),
          style: GoogleFonts.orbitron(
            textStyle: const TextStyle(
              fontSize: 40,
              color: Colors.white,
              fontWeight: FontWeight.w900,
              letterSpacing: 8,
            ),
          ),
          randomString: Source.alphabets,
          curve: Curves.easeIn,
          overflow: TextOverflow.ellipsis,
          maxLines: 2,
          onFinished: () {
            Future.delayed(const Duration(seconds: 2), () {
              Get.offAllNamed(AppRoutes.home);
            });
          },
        ),
      ),
    );
  }
}
