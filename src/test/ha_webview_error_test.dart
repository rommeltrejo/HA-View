import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/widgets/ha_webview.dart';

void main() {
  group('describeLoadError', () {
    test('connection refused explains the likely cause', () {
      final text = describeLoadError('net::ERR_CONNECTION_REFUSED');
      expect(text, contains('refused the connection'));
      expect(text, contains('net::ERR_CONNECTION_REFUSED'));
    });

    test('name not resolved points at the address', () {
      final text = describeLoadError('net::ERR_NAME_NOT_RESOLVED');
      expect(text, contains('host name could not be found'));
    });

    test('timeouts share one explanation', () {
      expect(
        describeLoadError('net::ERR_CONNECTION_TIMED_OUT'),
        contains('timed out'),
      );
      expect(describeLoadError('net::ERR_TIMED_OUT'), contains('timed out'));
    });

    test('unknown errors pass through unchanged', () {
      expect(describeLoadError('net::ERR_SOMETHING_NEW'),
          'net::ERR_SOMETHING_NEW');
      expect(describeLoadError('The page answered with error 404.'),
          'The page answered with error 404.');
    });
  });
}
