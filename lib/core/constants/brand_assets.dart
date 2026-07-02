import 'dart:io';

abstract final class BrandAssets {
  static const folderPath = r'C:\Users\Sameer Ahmad Basra\Downloads\Kurchu';
  static const appFaviconPath = '$folderPath\\Kurchu Favicon.png';

  static File get appFaviconFile => File(appFaviconPath);

  static bool get hasAppFavicon => appFaviconFile.existsSync();
}
