import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/platform_info.dart' as platform_info;

void main() {
  test('platform flags are consistent on the test platform', () {
    // Tests run on the VM (native).
    expect(
      platform_info.isDesktop,
      platform_info.isWindows ||
          platform_info.isMacOS ||
          platform_info.isLinux,
    );
    expect(
      platform_info.isMobile,
      platform_info.isAndroid || platform_info.isIOS,
    );
    expect(platform_info.isDesktop || platform_info.isMobile, isTrue);
  });
}
