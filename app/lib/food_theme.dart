import 'package:material_ui/material_ui.dart';

const tomato = Color(0xffed5736);
const tint = Color(0xffe8efeb);
const forest = Color(0xff123f34);
const paper = Color(0xfffff9ed);
const ink = forest;
const line = Color(0xffdce2d9);

ThemeData foodTheme() {
  final colors = ColorScheme.fromSeed(seedColor: forest).copyWith(
    secondaryContainer: tint,
    onSecondaryContainer: forest,
    primary: forest,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: ink,
    surfaceContainerHighest: const Color(0xffe7eee6),
    outlineVariant: line,
    primaryContainer: const Color(0xffe8efeb),
    onPrimaryContainer: forest,
  );
  final base = ThemeData(
    fontFamily: 'Nunito',
    colorScheme: colors,
    useMaterial3: true,
  );
  final type = base.textTheme;
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: line),
  );
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: type.labelLarge!.copyWith(fontWeight: FontWeight.w800),
      ),
    ),
    textTheme: type.copyWith(
      bodyLarge: type.bodyLarge!.copyWith(fontWeight: FontWeight.w600),
      bodyMedium: type.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
      bodySmall: type.bodySmall!.copyWith(fontWeight: FontWeight.w700),
      labelLarge: type.labelLarge!.copyWith(fontWeight: FontWeight.w800),
      titleLarge: type.titleLarge!.copyWith(fontWeight: FontWeight.w900),
      headlineMedium: type.headlineMedium!.copyWith(
        fontWeight: FontWeight.w900,
        letterSpacing: -1.1,
        height: 1.12,
      ),
      headlineSmall: type.headlineSmall!.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.7,
      ),
      titleMedium: type.titleMedium!.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.25,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: paper,
      centerTitle: false,
      titleSpacing: 20,
      scrolledUnderElevation: 0,
      titleTextStyle: type.titleLarge!.copyWith(
        color: ink,
        fontWeight: FontWeight.w900,
        letterSpacing: -.7,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: line),
        borderRadius: BorderRadius.circular(20),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: forest, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(48, 50),
        textStyle: type.titleSmall!.copyWith(fontWeight: FontWeight.bold),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      height: 72,
      elevation: 0,
      indicatorColor: tint,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w700,
          color: states.contains(WidgetState.selected)
              ? forest
              : colors.onSurfaceVariant,
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      showDragHandle: true,
      backgroundColor: Colors.white,
    ),
    dividerColor: line,
  );
}

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.width = 130});
  final double width;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/logo.png',
    width: width,
    height: width,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

class Opening extends StatelessWidget {
  const Opening({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1150),
      child: child,
      builder: (context, t, content) {
        final bounce = Curves.easeOutBack.transform((t / .58).clamp(0, 1));
        final fade =
            1 - Curves.easeInOut.transform(((t - .76) / .24).clamp(0, 1));
        return Stack(
          fit: StackFit.expand,
          children: [
            content!,
            if (t < 1)
              Opacity(
                opacity: fade,
                child: ColoredBox(
                  color: paper,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.translate(
                            offset: Offset(0, 42 * (1 - bounce)),
                            child: Transform.rotate(
                              angle: (bounce - 1) * .62,
                              child: Transform.scale(
                                scale: .64 + .36 * bounce,
                                child: const AppLogo(width: 146),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Opacity(
                            opacity: ((t - .2) * 4).clamp(0, 1),
                            child: Text(
                              'Food Analyzer',
                              style: Theme.of(context).textTheme.headlineMedium!
                                  .copyWith(
                                    color: ink,
                                    decoration: TextDecoration.none,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
