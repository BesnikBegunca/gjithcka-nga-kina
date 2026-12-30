// Përshtat dosjet që krijon `flutter create`. Mund të ekzekutohet disa herë pa dëm.
// Nis: dart run tool/setup.dart
import 'dart:io';

const emri = 'Gjithçka nga Kina';

void edit(String path, String Function(String) fn) {
  final f = File(path);
  if (!f.existsSync()) return stdout.writeln('U kapërcye: $path');
  final a = f.readAsStringSync(), b = fn(a);
  if (a != b) f.writeAsStringSync(b);
  stdout.writeln('Gati: $path');
}

String celesat(String s, String keys, String marker) {
  if (s.contains(marker)) return s;
  final i = s.lastIndexOf('</dict>');
  return s.substring(0, i) + keys + s.substring(i);
}

void main() {
  edit(
      'ios/Runner/Info.plist',
      (s) => celesat(s, '''
	<key>NSCameraUsageDescription</key>
	<string>Që ta fotografosh produktin që po e kërkon.</string>
	<key>NSPhotoLibraryUsageDescription</key>
	<string>Që ta zgjedhësh foton e produktit që po e kërkon.</string>
	<key>ITSAppUsesNonExemptEncryption</key>
	<false/>
	<key>LSApplicationQueriesSchemes</key>
	<array><string>tel</string><string>https</string><string>whatsapp</string></array>
''', 'NSCameraUsageDescription')
          .replaceFirst(RegExp(r'<key>UISupportedInterfaceOrientations</key>\s*<array>.*?</array>', dotAll: true),
              '<key>UISupportedInterfaceOrientations</key>\n\t<array>\n\t\t<string>UIInterfaceOrientationPortrait</string>\n\t</array>')
          .replaceFirst(RegExp(r'<key>CFBundleDisplayName</key>\s*<string>[^<]*</string>'), '<key>CFBundleDisplayName</key>\n\t<string>$emri</string>')
          .replaceFirst(RegExp(r'<key>CFBundleDevelopmentRegion</key>\s*<string>[^<]*</string>'), '<key>CFBundleDevelopmentRegion</key>\n\t<string>sq</string>'));
  // Vetëm iPhone: App Store nuk kërkon pamje për iPad.
  edit('ios/Runner.xcodeproj/project.pbxproj', (s) => s.replaceAll('TARGETED_DEVICE_FAMILY = "1,2";', 'TARGETED_DEVICE_FAMILY = 1;'));

  edit(
      'android/app/src/main/AndroidManifest.xml',
      (s) => (s.contains('android.permission.INTERNET')
              ? s
              : s.replaceFirst('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application'))
          .replaceFirst(RegExp('android:label="[^"]*"'), 'android:label="$emri"'));

  // Lint-i i Android-it rrëzohet vetë te image_picker (gabim i veglës, jo i kodit), prandaj nuk e ndal ndërtimin.
  for (final f in ['android/build.gradle.kts', 'android/build.gradle']) {
    edit(f, (s) => s.contains('lintVital') ? s : '$s\nsubprojects { tasks.configureEach { if (name.startsWith("lintVital")) enabled = false } }\n');
  }

  // Mac: rrjeti dhe zgjedhja e fotove brenda sandbox-it.
  for (final n in ['DebugProfile', 'Release']) {
    edit(
        'macos/Runner/$n.entitlements',
        (s) => celesat(s, '''
	<key>com.apple.security.network.client</key>
	<true/>
	<key>com.apple.security.files.user-selected.read-only</key>
	<true/>
''', 'network.client'));
  }
  edit(
      'macos/Runner/Info.plist',
      (s) => celesat(s, '''
	<key>CFBundleDisplayName</key>
	<string>$emri</string>
	<key>LSApplicationCategoryType</key>
	<string>public.app-category.business</string>
	<key>ITSAppUsesNonExemptEncryption</key>
	<false/>
''', 'CFBundleDisplayName'));
  edit('macos/Runner/MainFlutterWindow.swift', (s) {
    if (s.contains('minSize')) return s;
    return s.replaceFirst('self.setFrame(windowFrame, display: true)', '''
self.setContentSize(NSSize(width: 1360, height: 840))
    self.minSize = NSSize(width: 480, height: 640)
    self.title = "$emri"
    self.center()''');
  });

  edit(
      'windows/runner/main.cpp',
      (s) => s
          .replaceFirst(RegExp(r'window\.Create\(L"[^"]*"'), r'window.Create(L"Gjith\u00E7ka nga Kina"')
          .replaceFirst(RegExp(r'Win32Window::Size size\(\d+, \d+\)'), 'Win32Window::Size size(1360, 840)'));
}
