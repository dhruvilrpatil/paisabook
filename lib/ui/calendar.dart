import 'package:material_ui/material_ui.dart';

final _firstDay = DateTime(1900, 1, 2);
final _lastDay = DateTime(2199, 12, 30);

/// Asks for a day.
Future<DateTime?> askForDay(BuildContext context, DateTime present) =>
    showDatePicker(
      context: context,
      initialDate: present,
      firstDate: _firstDay,
      lastDate: _lastDay,
      builder: _fitting,
    );

/// Asks for the first and the last of several days.
Future<DateTimeRange?> askForDays(
  BuildContext context, {
  DateTimeRange? present,
}) => showDateRangePicker(
  context: context,
  firstDate: _firstDay,
  lastDate: _lastDay,
  currentDate: DateTime.now(),
  initialDateRange: present,
  builder: _fitting,
);

/// Asks for a time of the day.
Future<TimeOfDay?> askForTime(BuildContext context, TimeOfDay present) =>
    showTimePicker(context: context, initialTime: present, builder: _fitting);

/// These dialogs of Flutter have a fixed height for what is typed. Neither the fields of
/// this app nor very large text would leave room there for what is wrong with it.
Widget _fitting(BuildContext context, Widget? dialog) {
  final theme = Theme.of(context);
  return MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 14,
          ),
          errorMaxLines: 1,
        ),
      ),
      child: dialog!,
    ),
  );
}
