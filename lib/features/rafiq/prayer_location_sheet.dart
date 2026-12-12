// material_ui migration is blocked: google_fonts and flutter_localizations still
// return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';
import '../../core/ui_kit.dart';
import 'prayer_times_ui.dart';

/// شيت اختيار الموقع (GPS أو مدينة أوفلاين) — منقول من prayer_times_screen.dart
/// (البند 7: تقسيم الملفات الكبيرة).

Future<void> showPrayerLocationSheet({
  required BuildContext context,
  required String currentLabel,
  required Color cardBg,
  required Color innerBg,
  required Color textColor,
  required Future<void> Function() onUseGps,
  required Future<void> Function(OfflineCityPreset city) onPickCity,
}) {
  String query = '';
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: cardBg,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSheetState) {
        final filtered = offlineCityPresets
            .where((c) =>
                c.name.contains(query.trim()) ||
                c.country.contains(query.trim()))
            .toList();

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          maxChildSize: 0.9,
          minChildSize: 0.45,
          builder: (_, scrollController) => Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'تحديد الموقع (أونلاين / أوفلاين)',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ThalabPalette.accent(context),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ThalabRadius.pill)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    onUseGps();
                  },
                  icon: const Icon(Icons.my_location_rounded),
                  label: const Text('تحديد موقعي تلقائياً عبر GPS'),
                ),
                const SizedBox(height: 12),
                TextField(
                  decoration: InputDecoration(
                    hintText: 'ابحث عن محافظتك أو مدينتك (بدون إنترنت)...',
                    prefixIcon: Icon(Icons.search_rounded,
                        color: ThalabPalette.accent(context)),
                    filled: true,
                    fillColor: innerBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(ThalabRadius.inner),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) => setSheetState(() => query = val),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final city = filtered[index];
                      final fullLabel = '${city.name}، ${city.country}';
                      final isSelected = currentLabel.startsWith(fullLabel);
                      return ListTile(
                        shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(ThalabRadius.inner)),
                        tileColor: isSelected
                            ? ThalabPalette.accent(context)
                                .withValues(alpha: 0.12)
                            : ThalabPalette.surfaceSunken(context),
                        leading: Icon(
                          Icons.location_city_rounded,
                          color: isSelected
                              ? ThalabPalette.accent(context)
                              : thalabMuted(context),
                        ),
                        title: Text(
                          fullLabel,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? ThalabPalette.accent(context)
                                : textColor,
                          ),
                        ),
                        subtitle: Text(
                          'إحداثيات محفوظة أوفلاين (${city.lat.toStringAsFixed(2)}, ${city.lng.toStringAsFixed(2)})',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded,
                                color: ThalabPalette.accent(context))
                            : null,
                        onTap: () async {
                          Navigator.pop(ctx);
                          await onPickCity(city);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
