part of 'qibla_screen.dart';

// جزء من نفس مكتبة qibla_screen.dart، فالدوال دي أعضاء في
// _QiblaScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// شيت اختيار المدينة وشيت «مفيش موقع».
/// اتقصّ من qibla_screen.dart زي ما هو، بلا أي تغيير.

extension _QiblaCitySheet on _QiblaScreenState {
  void _openCityPickerSheet() {
    final l10n = AppLocalizations.of(context);
    var query = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) {
          final isEn = l10n.localeName.startsWith('en');
          final cities = _QiblaScreenState._quickCities
              .where(
                (c) =>
                    query.isEmpty ||
                    c.name.contains(query) ||
                    c.nameEn.toLowerCase().contains(query.toLowerCase()),
              )
              .toList();
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.86,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                18,
                18,
                24 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.qiblaChangeLocationTitle,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.qiblaLocationPrivacyBody,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.55,
                      color: thalabMuted(context),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ThalabPalette.accent(context),
                      foregroundColor: ThalabPalette.onAccent(context),
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _refreshLocation();
                    },
                    icon: _isUpdating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.my_location_rounded),
                    label: Text(l10n.qiblaUseCurrentLocation),
                  ),
                  TextButton(
                    onPressed: _openNoLocationSheet,
                    child: Text(l10n.qiblaDontEnableLocation),
                  ),
                  TextField(
                    onChanged: (v) => setSheet(() => query = v.trim()),
                    decoration: InputDecoration(
                      hintText: l10n.qiblaSearchCity,
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: _innerBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.qiblaQuickCities,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: cities.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, idx) {
                        final c = cities[idx];
                        final bearing = QiblaMath.qiblaBearing(
                          c.lat,
                          c.lng,
                        ).round();
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          tileColor: _innerBg,
                          leading: Icon(
                            Icons.location_city_rounded,
                            color: ThalabPalette.accentReadable(context),
                          ),
                          title: Text(
                            isEn ? c.nameEn : c.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          trailing: Text(
                            '$bearing°',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: ThalabPalette.accentReadable(context),
                            ),
                          ),
                          onTap: () async {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setDouble('saved_lat', c.lat);
                            await prefs.setDouble('saved_lng', c.lng);
                            await prefs.setString('saved_loc_name', c.name);
                            await prefs.setString(
                              'saved_loc_mode',
                              savedLocModeOffline,
                            );
                            await prefs.remove('qibla_gps_accuracy_m');
                            RafiqNotificationsService.instance
                                .requestResyncFromSavedLocation();
                            if (mounted) {
                              setState(() {
                                _permissionDenied = false;
                                _gpsAccuracyM = null;
                                _lat = c.lat;
                                _lng = c.lng;
                                _locationLabel = c.name;
                              });
                              _refreshDeclination();
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.qiblaPrivacyNote,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: thalabMuted(context),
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

  /// بديل «مش عايز أفعّل الموقع»: شرح الخصوصية (الحساب على الجهاز)
  /// مع اختيار مدينة يدويًا بدل تفعيل الإذن.
  void _openNoLocationSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.qiblaPermissionTitle,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.qiblaPermissionBody,
              style: TextStyle(
                height: 1.65,
                color: thalabMuted(context),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ThalabPalette.accent(context),
                foregroundColor: ThalabPalette.onAccent(context),
                minimumSize: const Size(0, 48),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _refreshLocation();
              },
              child: Text(l10n.qiblaEnablePermission),
            ),
            TextButton(
              // يرجع لقائمة المدن اللي تحتها لاختيار مدينة يدويًا.
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.qiblaPickManually),
            ),
          ],
        ),
      ),
    );
  }
}
