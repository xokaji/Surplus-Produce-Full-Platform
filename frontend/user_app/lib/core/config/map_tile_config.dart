/// Central map tile configuration for all in-app `FlutterMap` views.
///
/// Uses free, zero-API-key OpenStreetMap standard tiles by default with an
/// automatic Esri World Street Map fallback so maps never display
/// "API KEY REQUIRED" tiles (such as Carto's restricted raster basemaps).
///
/// To override with a custom/paid tile provider later without editing code,
/// pass `--dart-define=MAP_TILE_URL=https://.../{z}/{x}/{y}.png?key=YOUR_KEY`.
class MapTileConfig {
  MapTileConfig._();

  static const String _envTileUrl = String.fromEnvironment('MAP_TILE_URL');

  static const String osmStandardUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  static const String esriWorldStreetUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}';

  static String get primaryTileUrl {
    final custom = _envTileUrl.trim();
    return custom.isNotEmpty ? custom : osmStandardUrl;
  }

  static String get fallbackTileUrl => esriWorldStreetUrl;

  static const String userAgentPackageName = 'com.surplify.surplify';

  static const int maxNativeZoom = 19;
}
