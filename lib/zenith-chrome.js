/**
 * Never draw a nested fake iPhone (Dynamic Island / 9:41 / bezel).
 * Add to Home Screen and the Capacitor shell should feel like a normal app.
 */
'use strict';

function zenithIsNativeShell(win) {
  win = win || (typeof window !== 'undefined' ? window : null);
  if (!win) return false;
  try {
    if (win.Capacitor && typeof win.Capacitor.isNativePlatform === 'function'
        && win.Capacitor.isNativePlatform()) {
      return true;
    }
  } catch (e) { /* ignore */ }
  try {
    var proto = win.location && win.location.protocol;
    if (proto === 'capacitor:' || proto === 'ionic:') return true;
  } catch (e) { /* ignore */ }
  try {
    var ua = (win.navigator && win.navigator.userAgent) || '';
    if (/Capacitor/i.test(String(ua))) return true;
  } catch (e) { /* ignore */ }
  return false;
}

function zenithShouldUseDeviceFrame() {
  return false;
}

function zenithApplyChromeDataset() {
  if (typeof document !== 'undefined') {
    document.documentElement.dataset.zenithChrome = 'native';
  }
  return false;
}

if (typeof module !== 'undefined' && module.exports) {
  module.exports = {
    zenithShouldUseDeviceFrame: zenithShouldUseDeviceFrame,
    zenithApplyChromeDataset: zenithApplyChromeDataset,
    zenithIsNativeShell: zenithIsNativeShell,
  };
}
if (typeof window !== 'undefined') {
  window.zenithShouldUseDeviceFrame = zenithShouldUseDeviceFrame;
  window.zenithApplyChromeDataset = zenithApplyChromeDataset;
  window.zenithIsNativeShell = zenithIsNativeShell;
}
