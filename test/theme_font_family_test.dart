// خط الواجهة المختار لازم يوصل لكل نصوص الثيم، مش للـTextTheme بس.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:thalab_app/core/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final preset in ThalabAccentPreset.values) {
    for (final family in const ['Cairo', 'Alexandria', 'Readex Pro']) {
      group('${preset.name} + $family', () {
        final theme = ThalabTheme.applyFontFamily(
          ThalabTheme.buildLightTheme(preset),
          family,
        );

        test('الـTextTheme', () {
          expect(theme.textTheme.bodyMedium?.fontFamily, family);
          expect(theme.textTheme.titleLarge?.fontFamily, family);
          expect(theme.primaryTextTheme.bodyMedium?.fontFamily, family);
        });

        test('عناوين القوائم', () {
          expect(theme.listTileTheme.titleTextStyle?.fontFamily, family);
          expect(theme.listTileTheme.subtitleTextStyle?.fontFamily, family);
        });

        test('الأزرار كلها', () {
          for (final style in [
            theme.textButtonTheme.style,
            theme.elevatedButtonTheme.style,
            theme.filledButtonTheme.style,
            theme.outlinedButtonTheme.style,
            theme.segmentedButtonTheme.style,
          ]) {
            expect(
              style?.textStyle?.resolve(<WidgetState>{})?.fontFamily,
              family,
            );
          }
        });

        test('الخانات والحوارات والشرائح والتلميحات', () {
          expect(theme.inputDecorationTheme.hintStyle?.fontFamily, family);
          expect(theme.dialogTheme.titleTextStyle?.fontFamily, family);
          expect(theme.dialogTheme.contentTextStyle?.fontFamily, family);
          expect(theme.snackBarTheme.contentTextStyle?.fontFamily, family);
          expect(theme.chipTheme.labelStyle?.fontFamily, family);
          expect(theme.tooltipTheme.textStyle?.fontFamily, family);
          expect(theme.popupMenuTheme.textStyle?.fontFamily, family);
          expect(
            theme.popupMenuTheme.labelTextStyle
                ?.resolve(<WidgetState>{})
                ?.fontFamily,
            family,
          );
        });

        test('عنوان شريط التطبيق', () {
          expect(theme.appBarTheme.titleTextStyle?.fontFamily, family);
        });
      });
    }
  }

  test('كل ثيمات المكونات النصية بتاخد العائلة وتبقي الحالات', () {
    const family = 'Alexandria';
    const style = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
    const selectedStyle = TextStyle(fontSize: 15, fontWeight: FontWeight.w800);
    final stateStyle = WidgetStateProperty.resolveWith<TextStyle?>(
      (states) => states.contains(WidgetState.selected) ? selectedStyle : style,
    );
    final button = ButtonStyle(textStyle: stateStyle);
    final base = ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange)
        .copyWith(
          badgeTheme: const BadgeThemeData(textStyle: style),
          bannerTheme: const MaterialBannerThemeData(contentTextStyle: style),
          bottomNavigationBarTheme: const BottomNavigationBarThemeData(
            selectedLabelStyle: selectedStyle,
            unselectedLabelStyle: style,
          ),
          chipTheme: const ChipThemeData(
            labelStyle: style,
            secondaryLabelStyle: selectedStyle,
          ),
          dataTableTheme: const DataTableThemeData(
            dataTextStyle: style,
            headingTextStyle: selectedStyle,
          ),
          datePickerTheme: DatePickerThemeData(
            headerHeadlineStyle: selectedStyle,
            headerHelpStyle: style,
            weekdayStyle: style,
            dayStyle: style,
            yearStyle: style,
            rangePickerHeaderHeadlineStyle: selectedStyle,
            rangePickerHeaderHelpStyle: style,
            cancelButtonStyle: button,
            confirmButtonStyle: button,
            toggleButtonTextStyle: style,
          ),
          dropdownMenuTheme: const DropdownMenuThemeData(textStyle: style),
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            extendedTextStyle: selectedStyle,
          ),
          inputDecorationTheme: const InputDecorationTheme(
            labelStyle: style,
            floatingLabelStyle: selectedStyle,
            helperStyle: style,
            hintStyle: style,
            errorStyle: style,
            prefixStyle: style,
            suffixStyle: style,
            counterStyle: style,
          ),
          listTileTheme: const ListTileThemeData(
            titleTextStyle: selectedStyle,
            subtitleTextStyle: style,
            leadingAndTrailingTextStyle: style,
          ),
          menuButtonTheme: MenuButtonThemeData(style: button),
          navigationBarTheme: NavigationBarThemeData(
            labelTextStyle: stateStyle,
          ),
          navigationDrawerTheme: NavigationDrawerThemeData(
            labelTextStyle: stateStyle,
          ),
          navigationRailTheme: const NavigationRailThemeData(
            selectedLabelTextStyle: selectedStyle,
            unselectedLabelTextStyle: style,
          ),
          searchBarTheme: SearchBarThemeData(
            textStyle: stateStyle,
            hintStyle: stateStyle,
          ),
          searchViewTheme: const SearchViewThemeData(
            headerTextStyle: selectedStyle,
            headerHintStyle: style,
          ),
          sliderTheme: const SliderThemeData(valueIndicatorTextStyle: style),
          tabBarTheme: const TabBarThemeData(
            labelStyle: selectedStyle,
            unselectedLabelStyle: style,
          ),
          timePickerTheme: TimePickerThemeData(
            cancelButtonStyle: button,
            confirmButtonStyle: button,
            dayPeriodTextStyle: style,
            dialTextStyle: style,
            helpTextStyle: style,
            hourMinuteTextStyle: selectedStyle,
            timeSelectorSeparatorTextStyle: stateStyle,
          ),
          toggleButtonsTheme: const ToggleButtonsThemeData(textStyle: style),
          tooltipTheme: const TooltipThemeData(textStyle: style),
        );

    final theme = ThalabTheme.applyFontFamily(base, family);
    final styles = <TextStyle?>[
      theme.badgeTheme.textStyle,
      theme.bannerTheme.contentTextStyle,
      theme.bottomNavigationBarTheme.selectedLabelStyle,
      theme.bottomNavigationBarTheme.unselectedLabelStyle,
      theme.chipTheme.labelStyle,
      theme.chipTheme.secondaryLabelStyle,
      theme.dataTableTheme.dataTextStyle,
      theme.dataTableTheme.headingTextStyle,
      theme.datePickerTheme.headerHeadlineStyle,
      theme.datePickerTheme.headerHelpStyle,
      theme.datePickerTheme.weekdayStyle,
      theme.datePickerTheme.dayStyle,
      theme.datePickerTheme.yearStyle,
      theme.datePickerTheme.rangePickerHeaderHeadlineStyle,
      theme.datePickerTheme.rangePickerHeaderHelpStyle,
      theme.datePickerTheme.toggleButtonTextStyle,
      theme.dropdownMenuTheme.textStyle,
      theme.floatingActionButtonTheme.extendedTextStyle,
      theme.inputDecorationTheme.labelStyle,
      theme.inputDecorationTheme.floatingLabelStyle,
      theme.inputDecorationTheme.helperStyle,
      theme.inputDecorationTheme.hintStyle,
      theme.inputDecorationTheme.errorStyle,
      theme.inputDecorationTheme.prefixStyle,
      theme.inputDecorationTheme.suffixStyle,
      theme.inputDecorationTheme.counterStyle,
      theme.listTileTheme.titleTextStyle,
      theme.listTileTheme.subtitleTextStyle,
      theme.listTileTheme.leadingAndTrailingTextStyle,
      theme.navigationRailTheme.selectedLabelTextStyle,
      theme.navigationRailTheme.unselectedLabelTextStyle,
      theme.searchViewTheme.headerTextStyle,
      theme.searchViewTheme.headerHintStyle,
      theme.sliderTheme.valueIndicatorTextStyle,
      theme.tabBarTheme.labelStyle,
      theme.tabBarTheme.unselectedLabelStyle,
      theme.timePickerTheme.dayPeriodTextStyle,
      theme.timePickerTheme.dialTextStyle,
      theme.timePickerTheme.helpTextStyle,
      theme.timePickerTheme.hourMinuteTextStyle,
      theme.toggleButtonsTheme.textStyle,
      theme.tooltipTheme.textStyle,
    ];
    for (final item in styles) {
      expect(item?.fontFamily, family);
    }

    for (final property in [
      theme.navigationBarTheme.labelTextStyle,
      theme.navigationDrawerTheme.labelTextStyle,
      theme.searchBarTheme.textStyle,
      theme.searchBarTheme.hintStyle,
      theme.timePickerTheme.timeSelectorSeparatorTextStyle,
      theme.menuButtonTheme.style?.textStyle,
      theme.datePickerTheme.cancelButtonStyle?.textStyle,
      theme.datePickerTheme.confirmButtonStyle?.textStyle,
      theme.timePickerTheme.cancelButtonStyle?.textStyle,
      theme.timePickerTheme.confirmButtonStyle?.textStyle,
    ]) {
      final normal = property?.resolve(<WidgetState>{});
      final selected = property?.resolve(<WidgetState>{WidgetState.selected});
      expect(normal?.fontFamily, family);
      expect(normal?.fontSize, style.fontSize);
      expect(selected?.fontFamily, family);
      expect(selected?.fontSize, selectedStyle.fontSize);
      expect(selected?.fontWeight, selectedStyle.fontWeight);
    }
  });

  test('الحجم والوزن ما اتغيروش من تظبيط الخط', () {
    final base = ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange);
    final themed = ThalabTheme.applyFontFamily(base, 'Cairo');
    expect(
      themed.listTileTheme.titleTextStyle?.fontSize,
      base.listTileTheme.titleTextStyle?.fontSize,
    );
    expect(
      themed.listTileTheme.titleTextStyle?.fontWeight,
      base.listTileTheme.titleTextStyle?.fontWeight,
    );
    expect(
      themed.textButtonTheme.style?.textStyle
          ?.resolve(<WidgetState>{})
          ?.fontSize,
      base.textButtonTheme.style?.textStyle?.resolve(<WidgetState>{})?.fontSize,
    );
  });

  test('الثيم الداكن بيتظبط كمان', () {
    final themed = ThalabTheme.applyFontFamily(
      ThalabTheme.buildDarkTheme(ThalabAccentPreset.royalBlue),
      'Alexandria',
    );
    expect(themed.listTileTheme.titleTextStyle?.fontFamily, 'Alexandria');
    expect(themed.textTheme.bodyLarge?.fontFamily, 'Alexandria');
    expect(themed.tooltipTheme.textStyle?.fontFamily, 'Alexandria');
    expect(themed.popupMenuTheme.textStyle?.fontFamily, 'Alexandria');
  });
}
