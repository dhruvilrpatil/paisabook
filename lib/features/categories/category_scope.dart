import 'package:material_ui/material_ui.dart';

import '../../domain/category.dart';
import '../../domain/money.dart';
import '../../ui/theme.dart';

/// Tells everything inside a book which categories there are.
class CategoryScope extends InheritedWidget {
  const CategoryScope({
    super.key,
    required this.categories,
    required super.child,
  });

  final BookCategories categories;

  static BookCategories of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CategoryScope>()?.categories ??
      BookCategories.builtIn;

  @override
  bool updateShouldNotify(CategoryScope old) => old.categories != categories;
}

/// The pictures to choose from. A category uses the one with its name, unless
/// another was chosen. Never rename one, because the names are stored.
const signs = <String, IconData>{
  'bills': Icons.receipt_long_outlined,
  'cable tv': Icons.live_tv_outlined,
  'cell phone': Icons.smartphone_outlined,
  'electricity': Icons.bolt_outlined,
  'heating': Icons.thermostat_outlined,
  'internet': Icons.language_outlined,
  'water': Icons.water_drop_outlined,
  'charity': Icons.volunteer_activism_outlined,
  'clothing': Icons.checkroom_outlined,
  'credit card': Icons.credit_card_outlined,
  'education': Icons.school_outlined,
  'entertainment': Icons.theaters_outlined,
  'food': Icons.restaurant,
  'fuel': Icons.local_gas_station_outlined,
  'gifts': Icons.card_giftcard_outlined,
  'groceries': Icons.shopping_cart_outlined,
  'health': Icons.monitor_heart_outlined,
  'home repair': Icons.handyman_outlined,
  'insurance': Icons.health_and_safety_outlined,
  'kids': Icons.child_care_outlined,
  'personal care': Icons.spa_outlined,
  'pets': Icons.pets_outlined,
  'rent': Icons.home_outlined,
  'salary': Icons.account_balance_wallet_outlined,
  'sales': Icons.storefront_outlined,
  'shopping': Icons.shopping_bag_outlined,
  'subscriptions': Icons.autorenew,
  'taxi': Icons.local_taxi_outlined,
  'transport': Icons.directions_bus_outlined,
  'travel': Icons.flight_outlined,
  'other': Icons.more_horiz,
  'breakfast': Icons.bakery_dining_outlined,
  'lunch': Icons.lunch_dining_outlined,
  'dinner': Icons.dinner_dining_outlined,
  'snacks': Icons.fastfood_outlined,
  'tea': Icons.emoji_food_beverage_outlined,
  'sweets': Icons.cake_outlined,
  'vegetables': Icons.eco_outlined,
  'auto': Icons.electric_rickshaw_outlined,
  'train': Icons.train_outlined,
  'metro': Icons.directions_subway_outlined,
  'parking': Icons.local_parking_outlined,
  'hotel': Icons.hotel_outlined,
  'movies': Icons.movie_outlined,
  'doctor': Icons.medical_services_outlined,
  'medicine': Icons.medication_outlined,
  'loan': Icons.request_quote_outlined,
  'investment': Icons.trending_up,
  'cleaning': Icons.cleaning_services_outlined,
  'coffee': Icons.local_cafe_outlined,
  'sport': Icons.sports_cricket_outlined,
  'gym': Icons.fitness_center_outlined,
  'music': Icons.music_note_outlined,
  'book': Icons.menu_book_outlined,
  'computer': Icons.computer_outlined,
  'work': Icons.work_outline,
  'office': Icons.apartment_outlined,
  'savings': Icons.savings_outlined,
  'tax': Icons.account_balance_outlined,
  'person': Icons.person_outline,
  'party': Icons.celebration_outlined,
  'farm': Icons.agriculture_outlined,
  'garden': Icons.local_florist_outlined,
  'laundry': Icons.local_laundry_service_outlined,
};

/// Chosen on purpose instead of a picture.
const letterSign = '';

/// The sign that a category called [label] shows.
String signOf(String label, String? chosen) {
  final own = Category.keyOf(label);
  return chosen ?? (signs.containsKey(own) ? own : letterSign);
}

/// A category as a picture, or as its first letter, in its own colour.
class CategoryMark extends StatelessWidget {
  const CategoryMark(this.name, this.category, {super.key, this.size = 38});

  final String name;

  /// Null for a name that nothing is known about.
  final Category? category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final ink = category == null ? colors.muted : colors.tone(category!.tone);
    final label = Category.labelOf(name.trim());
    final letter = label.characters.firstOrNull;
    final icon = signs[signOf(label, category?.sign)];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // Not see-through, because it lies on the line of the entries.
          color: Color.alphaBlend(ink.withValues(alpha: 0.16), colors.card),
        ),
        child: icon == null && letter != null
            ? Text(
                letter.toUpperCase(),
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w500,
                  height: 1,
                  color: ink,
                ),
              )
            : Icon(icon ?? Icons.label_outline, size: size * 0.54, color: ink),
      ),
    );
  }
}

/// How much of a monthly limit is gone, in words and as a bar.
class LimitLine extends StatelessWidget {
  const LimitLine({
    super.key,
    required this.spent,
    required this.limitMinor,
    required this.tone,
    this.period = 'this month',
  });

  final BigInt spent;
  final int limitMinor;
  final Color tone;

  /// Which month it is about.
  final String period;

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    final limit = BigInt.from(limitMinor);
    final isOver = spent > limit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${formatRupees(spent)} of ${formatRupees(limit)} $period'
          '${isOver ? ', over the limit' : ''}',
          style: Theme.of(context).textTheme.bodySmall!.copyWith(
            color: isOver ? colors.expense : null,
            fontFeatures: figures,
          ),
        ),
        const SizedBox(height: 5),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: isOver ? 1 : spent.toDouble() / limitMinor,
            minHeight: 4,
            borderRadius: const BorderRadius.all(Radius.circular(2)),
            backgroundColor: colors.raised,
            color: isOver ? colors.expense : tone,
          ),
        ),
      ],
    );
  }
}
