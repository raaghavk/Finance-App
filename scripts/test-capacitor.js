'use strict';

const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { zenithShouldUseDeviceFrame, zenithIsNativeShell } = require('../lib/zenith-chrome');
const { zenithSafeAreaFallback, zenithIsCapacitor } = require('../lib/ios-safe-area');

const root = path.join(__dirname, '..');

const config = JSON.parse(fs.readFileSync(path.join(root, 'capacitor.config.json'), 'utf8'));
assert.strictEqual(config.appId, 'app.zenith.finance');
assert.strictEqual(config.appName, 'Zenith');
assert.strictEqual(config.webDir, 'www');
assert.strictEqual(config.ios.contentInset, 'never');
assert.strictEqual(config.plugins.StatusBar.overlaysWebView, true);
assert.strictEqual(config.plugins.StatusBar.style, 'LIGHT');
assert.strictEqual(config.plugins.SplashScreen.launchAutoHide, true);
assert.strictEqual(config.plugins.SplashScreen.backgroundColor, '#2563EB');
assert.ok(config.plugins.Keyboard);
assert.strictEqual(config.plugins.Keyboard.resize, 'body');

const vercel = JSON.parse(fs.readFileSync(path.join(root, 'vercel.json'), 'utf8'));
assert.ok(Array.isArray(vercel.rewrites) && vercel.rewrites.length >= 6);
assert.ok(vercel.headers.some((h) => h.source === '/manifest.webmanifest'));

const html = fs.readFileSync(path.join(root, 'index.html'), 'utf8');
const zenithHtml = fs.readFileSync(path.join(root, 'Zenith.html'), 'utf8');
assert.match(html, /capacitor-bridge\.js/);
assert.match(zenithHtml, /capacitor-bridge\.js/);
assert.match(html, /viewport-fit=cover/);
assert.match(html, /--zenith-inset-top/);
assert.match(html, /--zenith-inset-bottom/);
assert.match(html, /env\(safe-area-inset-top/);
assert.match(html, /env\(safe-area-inset-bottom/);

assert.match(fs.readFileSync(path.join(root, 'components/Profile.jsx'), 'utf8'), /zenithIsNativeShell|zenithIsCapacitor/);

const app = fs.readFileSync(path.join(root, 'app.jsx'), 'utf8');
assert.match(app, /var\(--zenith-inset-bottom\)/);
assert.doesNotMatch(app, /env\(safe-area-inset-bottom, 0px\)/);

const docs = fs.readFileSync(path.join(root, 'docs/native-builds.md'), 'utf8');
assert.match(docs, /TestFlight/);
assert.match(docs, /Xcode/);
assert.match(docs, /App Store/);
assert.match(docs, /do not submit/i);
assert.match(docs, /DEVELOPMENT_TEAM/);
assert.match(docs, /CODE_SIGNING_ALLOWED=NO/);
assert.match(docs, /app\.zenith\.finance/);

const readme = fs.readFileSync(path.join(root, 'README.md'), 'utf8');
assert.match(readme, /npx cap run ios|npm run ios:sim|xcodebuild/);
assert.match(readme, /TestFlight/);

['resources/icon.png', 'resources/splash.png'].forEach((rel) => {
  assert.ok(fs.existsSync(path.join(root, rel)), rel);
  const buf = fs.readFileSync(path.join(root, rel));
  assert.ok(buf.length > 100, rel + ' too small');
  assert.strictEqual(buf[0], 0x89);
  assert.strictEqual(String.fromCharCode(buf[1], buf[2], buf[3]), 'PNG');
});

assert.strictEqual(zenithShouldUseDeviceFrame(), false);
assert.strictEqual(
  zenithIsNativeShell({ Capacitor: { isNativePlatform: () => true }, navigator: { userAgent: 'Mozilla' } }),
  true
);
assert.strictEqual(
  zenithIsNativeShell({ Capacitor: { isNativePlatform: () => false }, navigator: { userAgent: 'Mozilla' } }),
  false
);
assert.strictEqual(
  zenithIsCapacitor({ Capacitor: { isNativePlatform: () => true }, navigator: { userAgent: 'Mozilla' } }),
  true
);

const capPad = zenithSafeAreaFallback({
  location: { search: '', protocol: 'capacitor:', hostname: 'localhost' },
  navigator: { userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)' },
  Capacitor: { isNativePlatform: () => true },
  screen: { width: 430, height: 932 },
});
assert.strictEqual(capPad.standalone, true);
assert.strictEqual(capPad.top, 59);
assert.strictEqual(capPad.bottom, 34);

require('./prepare-www.js');
const wwwIndex = path.join(root, 'www', 'index.html');
assert.ok(fs.existsSync(wwwIndex));
assert.match(fs.readFileSync(wwwIndex, 'utf8'), /capacitor-bridge\.js/);
assert.ok(fs.existsSync(path.join(root, 'www', 'lib', 'capacitor-bridge.js')));
assert.ok(fs.existsSync(path.join(root, 'www', 'lib', 'tinyasr-engine.js')));
assert.ok(fs.existsSync(path.join(root, 'www', 'lib', 'tinyasr-worker.js')));
assert.ok(fs.existsSync(path.join(root, 'www', 'vendor', 'tinyasr', 'tinyasr.wasm')));
assert.ok(fs.existsSync(path.join(root, 'www', 'assets', 'voice', 'en-diesel-cash.wav')));
assert.ok(fs.existsSync(path.join(root, 'www', 'assets', 'voice', 'en-diesel-cash.bin')));
const wwwClips = JSON.parse(fs.readFileSync(path.join(root, 'www', 'assets', 'voice', 'clips.json'), 'utf8'));
assert.ok(wwwClips[0].wavBase64 && wwwClips[0].wavBase64.length > 100);
assert.ok(fs.existsSync(path.join(root, 'www', 'icons', 'icon-512.png')));
assert.ok(!fs.existsSync(path.join(root, 'www', 'api')));
assert.ok(!fs.existsSync(path.join(root, 'www', 'lib', 'server')));

const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'));
assert.ok(pkg.dependencies['@capacitor/core']);
assert.ok(pkg.dependencies['@capacitor/ios']);
assert.ok(pkg.dependencies['@capacitor/android']);
assert.ok(pkg.dependencies['@capacitor/splash-screen']);
assert.ok(pkg.dependencies['@capacitor/status-bar']);
assert.ok(pkg.dependencies['@capacitor/keyboard']);

assert.ok(fs.existsSync(path.join(root, 'ios', 'App', 'App.xcodeproj', 'project.pbxproj')));
assert.ok(fs.existsSync(path.join(root, 'android', 'app', 'build.gradle')));
assert.match(fs.readFileSync(path.join(root, 'android', 'app', 'src', 'main', 'res', 'values', 'colors.xml'), 'utf8'), /#2563EB/);
const plist = fs.readFileSync(path.join(root, 'ios', 'App', 'App', 'Info.plist'), 'utf8');
assert.match(plist, /UIStatusBarStyleDarkContent/);
assert.match(plist, /ITSAppUsesNonExemptEncryption/);
assert.match(plist, /UIApplicationSceneManifest/);
assert.match(plist, /SceneDelegate/);
assert.match(plist, /NSMicrophoneUsageDescription/);
assert.match(html, /tinyasr-engine\.js/);
assert.match(zenithHtml, /tinyasr-engine\.js/);
assert.ok(fs.existsSync(path.join(root, 'ios', 'App', 'App', 'SceneDelegate.swift')));
assert.match(fs.readFileSync(path.join(root, 'ios', 'App', 'App', 'SceneDelegate.swift'), 'utf8'), /CAPBridgeViewController|Main/);
const pbx = fs.readFileSync(path.join(root, 'ios', 'App', 'App.xcodeproj', 'project.pbxproj'), 'utf8');
assert.match(pbx, /app\.zenith\.finance/);
assert.match(pbx, /DEVELOPMENT_TEAM = ""/);
assert.match(pbx, /CODE_SIGNING_REQUIRED\[sdk=iphonesimulator\*\]/);

console.log('capacitor ios shell ok');
