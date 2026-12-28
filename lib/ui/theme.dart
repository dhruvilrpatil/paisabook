import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The colours of PaisaBook. Income is green and expense is red, blue is for
/// what can be pressed, turmeric for what is still waiting. Colour never carries a meaning alone; a word or sign
/// always does.
@immutable
class PaisaColors extends ThemeExtension<PaisaColors> {
  const PaisaColors({
    required this.page,
    required this.card,
    required this.raised,
    required this.sunken,
    required this.line,
    required this.outline,
    required this.ink,
    required this.muted,
    required this.brand,
    required this.fill,
    required this.onFill,
    required this.brandSoft,
    required this.onBrandSoft,
    required this.income,
    required this.incomeFill,
    required this.incomeSoft,
    required this.expense,
    required this.expenseFill,
    required this.expenseSoft,
    required this.waiting,
    required this.waitingSoft,
    required this.attention,
    required this.attentionSoft,
    required this.bar,
    required this.onBar,
    required this.inks,
    required this.tones,
  });

  final Color page;
  final Color card;
  final Color raised;
  final Color sunken;
  final Color line;
  final Color outline;
  final Color ink;
  final Color muted;

  /// Everything that can be pressed or is chosen. For words, signs and lines.
  final Color brand;

  /// The same as a ground, with [onFill] for the words on it.
  final Color fill;
  final Color onFill;
  final Color brandSoft;
  final Color onBrandSoft;

  /// Money coming in. The ground takes [onFill] as well.
  final Color income;
  final Color incomeFill;
  final Color incomeSoft;

  /// Money going out. The ground takes [onFill] as well.
  final Color expense;
  final Color expenseFill;
  final Color expenseSoft;
  final Color waiting;
  final Color waitingSoft;
  final Color attention;
  final Color attentionSoft;

  /// The bar that names a month and stays on top of its entries.
  final Color bar;
  final Color onBar;

  /// After the banknotes from ₹10 to ₹2,000, without the grey ₹500 one, which
  /// would look switched off. Used to tell books and members apart at a glance,
  /// never to mean anything.
  final List<Color> inks;

  /// One for each category, as far apart from each other as possible. The first
  /// ones belong to the built-in categories, in their order.
  final List<Color> tones;

  Color tone(int index) => tones[index % tones.length];

  static PaisaColors of(BuildContext context) =>
      Theme.of(context).extension<PaisaColors>()!;

  static const _paleInks = [
    Color(0xFFD9A98C),
    Color(0xFFC6CC63),
    Color(0xFF7CC4EA),
    Color(0xFFBDB3EE),
    Color(0xFFEFC04E),
    Color(0xFFEC9DCC),
  ];

  static const _brightTones = [
    Color(0xFFFF908A),
    Color(0xFFD6EABB),
    Color(0xFFC772F6),
    Color(0xFF9CFF78),
    Color(0xFFFEB89C),
    Color(0xFFFFB0CF),
    Color(0xFF9ED4EC),
    Color(0xFFD5A4BB),
    Color(0xFF7FB9F9),
    Color(0xFF70FAFE),
    Color(0xFF6CABAD),
    Color(0xFFF082FB),
    Color(0xFFFF9649),
    Color(0xFFB89872),
    Color(0xFFFF87BB),
    Color(0xFF56B926),
    Color(0xFF20D0B7),
    Color(0xFFFE6652),
    Color(0xFF9C99C5),
    Color(0xFFE3B6FF),
    Color(0xFFFFD4E0),
    Color(0xFF80FEC5),
    Color(0xFFFEBF12),
    Color(0xFF52D358),
    Color(0xFF1AF091),
    Color(0xFFF360B4),
    Color(0xFFB9A3FF),
    Color(0xFFB4BF12),
    Color(0xFF9B8AFE),
    Color(0xFF5E9EFD),
    Color(0xFFB6BCBF),
    Color(0xFFD1F339),
    Color(0xFFC086C5),
    Color(0xFF17E8D9),
    Color(0xFFC3C6F5),
    Color(0xFF88BDD5),
    Color(0xFFCBB086),
    Color(0xFFFEDAB8),
    Color(0xFF83E85C),
    Color(0xFFFEA8F6),
    Color(0xFFEE96B1),
    Color(0xFF9496E1),
    Color(0xFF99A577),
    Color(0xFFB5F0DE),
    Color(0xFFFE7DE3),
    Color(0xFFB17EFF),
    Color(0xFFD694FD),
    Color(0xFFD7D209),
    Color(0xFFFFDE85),
    Color(0xFFA1AEFA),
    Color(0xFFD88767),
    Color(0xFF76C997),
    Color(0xFF58A7DC),
    Color(0xFF8CFFA7),
    Color(0xFFFFD0F9),
    Color(0xFFF2BABF),
    Color(0xFFE5C49C),
    Color(0xFFC18E9D),
    Color(0xFFE068D8),
    Color(0xFFBDF3AB),
    Color(0xFFD79CDC),
    Color(0xFF15BA81),
    Color(0xFFBBD4A8),
    Color(0xFFD9818C),
    Color(0xFFB2AEDC),
    Color(0xFFDAA698),
    Color(0xFFBCE9FE),
    Color(0xFFAAE02F),
    Color(0xFFD181AA),
    Color(0xFF9CC09A),
    Color(0xFFE4BCDF),
    Color(0xFFC39183),
    Color(0xFFE6DAFE),
  ];

  /// The same hues for a light ground.
  static const _deepTones = [
    Color(0xFF9D051C),
    Color(0xFF74855A),
    Color(0xFF5B007F),
    Color(0xFF3D9406),
    Color(0xFFAE4104),
    Color(0xFF984C6D),
    Color(0xFF3D7086),
    Color(0xFF6D4359),
    Color(0xFF1C548D),
    Color(0xFF028F93),
    Color(0xFF034648),
    Color(0xFF81168C),
    Color(0xFF7F3E00),
    Color(0xFF523711),
    Color(0xFF950259),
    Color(0xFF1A4901),
    Color(0xFF0F6054),
    Color(0xFF760A03),
    Color(0xFF3C375D),
    Color(0xFF7E5596),
    Color(0xFFD03C79),
    Color(0xFF139466),
    Color(0xFF856305),
    Color(0xFF056513),
    Color(0xFF047D49),
    Color(0xFF6F014B),
    Color(0xFF5D2DAE),
    Color(0xFF525808),
    Color(0xFF401298),
    Color(0xFF03397F),
    Color(0xFF565C5E),
    Color(0xFF738800),
    Color(0xFF58245D),
    Color(0xFF067971),
    Color(0xFF63648E),
    Color(0xFF26596F),
    Color(0xFF664E26),
    Color(0xFF987653),
    Color(0xFF317D01),
    Color(0xFFA1319B),
    Color(0xFF813450),
    Color(0xFF363274),
    Color(0xFF394217),
    Color(0xFF528A7A),
    Color(0xFF8C0779),
    Color(0xFF50038F),
    Color(0xFF74209C),
    Color(0xFF706D06),
    Color(0xFF997902),
    Color(0xFF434B8E),
    Color(0xFF682504),
    Color(0xFF046339),
    Color(0xFF044262),
    Color(0xFF0A9645),
    Color(0xFFB848B2),
    Color(0xFF8A595F),
    Color(0xFF80633E),
    Color(0xFF582E3C),
    Color(0xFF670463),
    Color(0xFF5B8C4A),
    Color(0xFF6F3B74),
    Color(0xFF074931),
    Color(0xFF5B7149),
    Color(0xFF6A1D2D),
    Color(0xFF514D75),
    Color(0xFF724539),
    Color(0xFF008AB3),
    Color(0xFF567506),
    Color(0xFF641F47),
    Color(0xFF3C5C3B),
    Color(0xFF7E5B7B),
    Color(0xFF5A3024),
    Color(0xFF915ADB),
  ];

  static const dark = PaisaColors(
    page: Color(0xFF1E2327),
    card: Color(0xFF141C1F),
    raised: Color(0xFF293136),
    sunken: Color(0xFF10171A),
    line: Color(0xFF313B40),
    outline: Color(0xFF7B8C94),
    ink: Color(0xFFE4E9EB),
    muted: Color(0xFF9AA7AD),
    brand: Color(0xFF52B2E4),
    fill: Color(0xFF1678A8),
    onFill: Color(0xFFFFFFFF),
    brandSoft: Color(0xFF15313D),
    onBrandSoft: Color(0xFFBFE4F6),
    income: Color(0xFF5FCB8A),
    incomeFill: Color(0xFF1B7A48),
    incomeSoft: Color(0xFF17301F),
    expense: Color(0xFFFF7D73),
    expenseFill: Color(0xFFBC3232),
    expenseSoft: Color(0xFF362023),
    waiting: Color(0xFFF2BC57),
    waitingSoft: Color(0xFF3A2F14),
    attention: Color(0xFFFFA08B),
    attentionSoft: Color(0xFF45231B),
    bar: Color(0xFF000000),
    onBar: Color(0xFFE4E9EB),
    inks: _paleInks,
    tones: _brightTones,
  );

  static const light = PaisaColors(
    page: Color(0xFFEEF3F5),
    card: Color(0xFFFFFFFF),
    raised: Color(0xFFE3EBEE),
    sunken: Color(0xFFDCE6EA),
    line: Color(0xFFC6D3D9),
    outline: Color(0xFF6B7F88),
    ink: Color(0xFF10212B),
    muted: Color(0xFF475A63),
    brand: Color(0xFF0E6794),
    fill: Color(0xFF1678A8),
    onFill: Color(0xFFFFFFFF),
    brandSoft: Color(0xFFD3EAF5),
    onBrandSoft: Color(0xFF0A4463),
    income: Color(0xFF176B3C),
    incomeFill: Color(0xFF1B7A48),
    incomeSoft: Color(0xFFD8F0E1),
    expense: Color(0xFFA92B25),
    expenseFill: Color(0xFFBC3232),
    expenseSoft: Color(0xFFFBE3E1),
    waiting: Color(0xFF7E4D00),
    waitingSoft: Color(0xFFFFEFCF),
    attention: Color(0xFFA83418),
    attentionSoft: Color(0xFFFFE6DE),
    bar: Color(0xFF0C2C3D),
    onBar: Color(0xFFF2FAFC),
    inks: [
      Color(0xFF8A4B2A),
      Color(0xFF6E7518),
      Color(0xFF0F6FA8),
      Color(0xFF6454B4),
      Color(0xFF8F6400),
      Color(0xFFA0307A),
    ],
    tones: _deepTones,
  );

  /// For everything that stands on the night at the top of a page, which is the
  /// same in light and dark. Its grounds let the light through. See [OnHead].
  static const head = PaisaColors(
    page: HeadColors.night,
    card: HeadColors.night,
    raised: Color(0xCC161D40),
    sunken: Color(0x99070B1A),
    line: Color(0x33FFFFFF),
    outline: Color(0x99FFFFFF),
    ink: HeadColors.ink,
    muted: Color(0xFFC6DEE6),
    brand: Color(0xFFA5E5F7),
    fill: HeadColors.ink,
    onFill: HeadColors.night,
    brandSoft: Color(0xCC161D40),
    onBrandSoft: HeadColors.ink,
    income: Color(0xFF8FE8B0),
    incomeFill: Color(0xFF1B7A48),
    incomeSoft: Color(0xCC161D40),
    expense: Color(0xFFFFBDB6),
    expenseFill: Color(0xFFBC3232),
    expenseSoft: Color(0xCC161D40),
    waiting: Color(0xFFFFD98B),
    waitingSoft: Color(0x99070B1A),
    attention: Color(0xFFFFC9BC),
    attentionSoft: Color(0x99070B1A),
    bar: Color(0xFF000000),
    onBar: HeadColors.ink,
    inks: _paleInks,
    tones: _brightTones,
  );

  @override
  PaisaColors copyWith() => this;

  // The sets are chosen separately, so there is nothing useful in between.
  @override
  PaisaColors lerp(PaisaColors? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

/// The night at the top of every page, and the colours of the light in it. See
/// `Aurora` and `LightRays`.
abstract final class HeadColors {
  static const night = Color(0xFF070B1A);
  static const ink = Color(0xFFF2FAFC);

  /// From left to right: violet, blue, green and back, as on the site of React Bits.
  /// The green there is so bright that no words could be read on it. These are the
  /// lightest shades on which they can.
  static const lights = [
    Color(0xFF6827FD),
    Color(0xFF5E31FB),
    Color(0xFF4541F4),
    Color(0xFF224DE9),
    Color(0xFF0051E3),
    Color(0xFF0063A2),
    Color(0xFF006979),
    Color(0xFF006C5E),
    Color(0xFF006D4D),
    Color(0xFF006C5E),
    Color(0xFF006979),
    Color(0xFF0063A2),
    Color(0xFF0051E3),
    Color(0xFF224DE9),
    Color(0xFF4541F4),
    Color(0xFF5E31FB),
    Color(0xFF6827FD),
  ];

  /// How strong the light is below the bar at the top, where charts stand.
  static const belowBar = 0.6;

  /// How strong a light may be at [y], a part of the height of the page.
  static double depth(double y) {
    final t = ((y - 0.09) / 0.12).clamp(0.0, 1.0);
    return 1 - (1 - belowBar) * t * t * (3 - 2 * t);
  }

  /// Where a light may be as bright as its source, from 0 to 1: only behind the name of
  /// the book, which has a ground of its own. [x] counts from there and [y] from the top.
  static double source(double x, double y) {
    double inside(double at, double from, double to) =>
        1 - ((at - from) / (to - from)).clamp(0.0, 1.0);
    return inside(x.abs(), 44, 86) * inside(y, 30, 66);
  }
}

/// Income and expense as bars and signs on the night. Stronger than the words
/// there, which have to be lighter to be read.
abstract final class HeadMarks {
  static const income = Color(0xFF5FCB8A);
  static const expense = Color(0xFFFF7D73);
}

/// Digits of equal width, so that amounts line up and can roll in place.
const figures = [FontFeature.tabularFigures()];

const cardRadius = BorderRadius.all(Radius.circular(20));
const controlRadius = BorderRadius.all(Radius.circular(14));

ThemeData paisaTheme(Brightness brightness) => _themeOf(
  brightness == Brightness.dark ? PaisaColors.dark : PaisaColors.light,
  brightness,
);

final _headTheme = _themeOf(PaisaColors.head, Brightness.dark);

/// Gives everything in [child] the colours for the night at the top of a page.
class OnHead extends StatelessWidget {
  const OnHead({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: _headTheme,
    child: DefaultTextStyle(
      style: _headTheme.textTheme.bodyMedium!,
      child: IconTheme(
        data: _headTheme.iconTheme,
        // A drawer brings the one of the page along, with its dark letters.
        child: ListTileTheme(data: _headTheme.listTileTheme, child: child),
      ),
    ),
  );
}

/// How the device draws its own signs over the app. Those at the top always stand on the
/// night. Those at the bottom, such as the buttons to go back and home, stand on the page,
/// which may be light. Where the page is dark down to its end, [isNight] is true.
SystemUiOverlayStyle deviceBars(BuildContext context, {bool isNight = false}) {
  final isLight = !isNight && Theme.of(context).brightness == Brightness.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    // For an iPhone, which names what is behind the signs.
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: isNight
        ? HeadColors.night
        : PaisaColors.of(context).page,
    systemNavigationBarIconBrightness: isLight
        ? Brightness.dark
        : Brightness.light,
  );
}

ThemeData _themeOf(PaisaColors c, Brightness brightness) {
  final base = ThemeData(
    brightness: brightness,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: c.brand,
      onPrimary: c.page,
      primaryContainer: c.brandSoft,
      onPrimaryContainer: c.onBrandSoft,
      secondary: c.brand,
      onSecondary: c.page,
      secondaryContainer: c.brandSoft,
      onSecondaryContainer: c.onBrandSoft,
      error: c.attention,
      onError: c.page,
      errorContainer: c.attentionSoft,
      onErrorContainer: c.attention,
      surface: c.page,
      onSurface: c.ink,
      onSurfaceVariant: c.muted,
      surfaceContainerLowest: c.sunken,
      surfaceContainerLow: c.card,
      surfaceContainer: c.card,
      surfaceContainerHigh: c.raised,
      surfaceContainerHighest: c.raised,
      outline: c.outline,
      outlineVariant: c.line,
    ),
  );
  TextStyle style(
    double size,
    FontWeight weight, {
    double spacing = 0,
    double height = 1.35,
    Color? color,
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: spacing,
    height: height,
    color: color ?? c.ink,
  );
  final text = base.textTheme.merge(
    TextTheme(
      displaySmall: style(44, FontWeight.w400, spacing: -1, height: 1.12),
      headlineMedium: style(32, FontWeight.w400, spacing: -0.5, height: 1.2),
      headlineSmall: style(26, FontWeight.w500, spacing: -0.3, height: 1.25),
      titleLarge: style(20, FontWeight.w500, spacing: -0.1, height: 1.3),
      titleMedium: style(16.5, FontWeight.w500),
      titleSmall: style(14, FontWeight.w500),
      bodyLarge: style(16, FontWeight.w400, height: 1.45),
      bodyMedium: style(15, FontWeight.w400, height: 1.45),
      bodySmall: style(13, FontWeight.w400, color: c.muted),
      labelLarge: style(15, FontWeight.w500),
      labelMedium: style(13, FontWeight.w500),
    ),
  );
  const shape = RoundedRectangleBorder(borderRadius: controlRadius);
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: controlRadius,
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    extensions: [c],
    scaffoldBackgroundColor: c.page,
    iconTheme: IconThemeData(color: c.ink),
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: c.page,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 4,
      titleTextStyle: text.titleLarge,
      iconTheme: IconThemeData(color: c.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: shape,
        backgroundColor: c.fill,
        foregroundColor: c.onFill,
        disabledBackgroundColor: c.raised,
        disabledForegroundColor: c.muted,
        textStyle: text.labelLarge!.copyWith(fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: shape,
        foregroundColor: c.ink,
        side: BorderSide(color: c.outline),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(c.outline),
      enabledBorder: border(c.outline),
      disabledBorder: border(c.line),
      focusedBorder: border(c.brand, 2),
      errorBorder: border(c.attention),
      focusedErrorBorder: border(c.attention, 2),
      labelStyle: text.bodyLarge!.copyWith(color: c.muted),
      errorMaxLines: 3,
      helperMaxLines: 3,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(
          backgroundColor: HeadColors.night,
        ),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(
          backgroundColor: HeadColors.night,
        ),
      },
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.card,
      // On a wide screen a line of text would otherwise be as wide as the screen. The
      // clock needs 524.
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 560),
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(24)),
        side: BorderSide(color: c.line),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.raised,
      surfaceTintColor: Colors.transparent,
      textStyle: text.bodyLarge,
      shape: RoundedRectangleBorder(
        borderRadius: controlRadius,
        side: BorderSide(color: c.line),
      ),
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    listTileTheme: ListTileThemeData(
      iconColor: c.muted,
      titleTextStyle: text.titleMedium,
      subtitleTextStyle: text.bodySmall,
      shape: const RoundedRectangleBorder(borderRadius: controlRadius),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: c.ink,
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      textStyle: text.labelMedium!.copyWith(color: c.page),
    ),
  );
}

/// A plain raised surface. Most content sits on one of these.
class PaisaCard extends StatelessWidget {
  const PaisaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return Material(
      color: color ?? colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: cardRadius,
        side: BorderSide(color: colors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
