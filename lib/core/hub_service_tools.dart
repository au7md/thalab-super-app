part of 'thalab_hub_service.dart';

/// الأدوات المفضلة والأخيرة — اتقصّت من thalab_hub_service.dart زي ما هي.
extension ThalabHubTools on ThalabHubService {
  Future<void> _ensureToolsLoaded() async {
    final running = _running;
    if (running != null) {
      await running;
    } else {
      await init();
    }
  }

  bool isFavoriteTool(String id) =>
      ToolOrganization.isFavorite(favoriteTools, id);

  Future<void> toggleFavoriteTool(String id) async {
    await _ensureToolsLoaded();
    favoriteTools = ToolOrganization.toggleFavorite(favoriteTools, id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(ToolOrganization.favoritesKey, favoriteTools);
    _notify();
  }

  Future<void> registerToolUse(String id) async {
    await _ensureToolsLoaded();
    recentTools = ToolOrganization.registerRecent(recentTools, id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(ToolOrganization.recentsKey, recentTools);
    _notify();
  }

  Future<void> clearRecentTools() async {
    await _ensureToolsLoaded();
    recentTools = <String>[];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(ToolOrganization.recentsKey, recentTools);
    _notify();
  }
}
