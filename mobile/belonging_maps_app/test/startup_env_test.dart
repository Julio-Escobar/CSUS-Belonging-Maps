import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

// .env isn't bundled as an asset anymore, so main() has to start without it.
// The old dotenv.load() threw here and the app hung on the splash screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loading .env without isOptional throws when the file is missing', () {
    expect(dotenv.load(), throwsA(anything));
  });

  test('main loads .env as optional, so a missing file is fine', () async {
    await dotenv.load(isOptional: true);
    expect(dotenv.isInitialized, isTrue);
    expect(dotenv.env['ARCGIS_API_KEY'], isNull);
  });
}
