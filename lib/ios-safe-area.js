/**
 * iPhone PWAs with black-translucent status bars paint under the Dynamic Island.
 * env(safe-area-inset-*) is sometimes 0 in standalone Safari and in WKWebView,
 * so we set CSS fallbacks from screen size. iPhone 14 Pro Max is 430×932 CSS pixels.
 *
 * Capacitor's WKWebView is not Safari standalone — treat it as native so the
 * same fallbacks apply when env() reports 0.
 *
 * Do not set height: -webkit-fill-available on html/body/#root — that plus
 * overflow:hidden collapses standalone Safari to a white screen.
 */
'use strict';

function zenithIsCapacitor(win) {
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

function zenithIosStandalone(win) {
  const nav = (win && win.navigator) || {};
  const standalone = !!(nav.standalone
    || (win.matchMedia && win.matchMedia('(display-mode: standalone)').matches)
    || (win.matchMedia && win.matchMedia('(display-mode: fullscreen)').matches)
    || zenithIsCapacitor(win));
  const isIos = /iP(hone|ad|od)/.test(String(nav.userAgent || ''))
    || zenithIsCapacitor(win);
  return { standalone: standalone, isIos: isIos, capacitor: zenithIsCapacitor(win) };
}

function zenithSafeAreaFallback(win) {
  const loc = win && win.location;
  if (loc && /(?:\?|&)iphone=1(?:&|$)/.test(String(loc.search || ''))) {
    return { top: 59, bottom: 34, standalone: true, isIos: true, simulated: true, capacitor: false };
  }
  const info = zenithIosStandalone(win);
  if (!info.isIos || !info.standalone) {
    return { top: 0, bottom: 0, standalone: info.standalone, isIos: info.isIos, capacitor: !!info.capacitor };
  }
  const screen = (win && win.screen) || {};
  const long = Math.max(Number(screen.height) || 0, Number(screen.width) || 0);
  const native = { standalone: true, isIos: true, capacitor: !!info.capacitor };
  // 14 Pro Max / Plus / large island phones
  if (long >= 900) return Object.assign({ top: 59, bottom: 34 }, native);
  // iPhone X–14 / 14 Pro
  if (long >= 812) return Object.assign({ top: 47, bottom: 34 }, native);
  return Object.assign({ top: 20, bottom: 0 }, native);
}

function zenithLockViewport(win) {
  const target = win || (typeof window !== 'undefined' ? window : null);
  if (!target || !target.document || typeof target.document.getElementById !== 'function') return 0;
  const vv = target.visualViewport;
  const h = (vv && Number(vv.height)) || Number(target.innerHeight) || 0;
  if (h < 100) return 0;
  const root = target.document.getElementById('root');
  if (root && root.style) {
    root.style.height = h + 'px';
    root.style.minHeight = h + 'px';
  }
  if (target.document.body && target.document.body.style) {
    target.document.body.style.minHeight = h + 'px';
  }
  return h;
}

function zenithBindKeyboard(win) {
  const target = win || (typeof window !== 'undefined' ? window : null);
  if (!target || !target.document) return;
  const root = target.document.documentElement;
  function syncKeyboard() {
    const vv = target.visualViewport;
    const inner = Number(target.innerHeight) || 0;
    const kb = vv ? Math.max(0, inner - Number(vv.height) - Number(vv.offsetTop || 0)) : 0;
    if (root && root.style && root.style.setProperty) {
      root.style.setProperty('--zenith-keyboard', kb + 'px');
    }
    zenithLockViewport(target);
  }
  if (target.visualViewport && !target.__zenithKbBound) {
    target.__zenithKbBound = true;
    target.visualViewport.addEventListener('resize', syncKeyboard);
    target.visualViewport.addEventListener('scroll', syncKeyboard);
  }
  if (!target.__zenithFocusBound && target.document.addEventListener) {
    target.__zenithFocusBound = true;
    target.document.addEventListener('focusin', function (e) {
      const el = e && e.target;
      if (!el) return;
      const tag = String(el.tagName || '').toUpperCase();
      if (tag !== 'INPUT' && tag !== 'TEXTAREA' && tag !== 'SELECT') return;
      setTimeout(function () {
        try {
          if (typeof el.scrollIntoView === 'function') {
            el.scrollIntoView({ block: 'center', behavior: 'smooth' });
          }
        } catch (err) { /* ignore */ }
      }, 280);
    });
  }
  syncKeyboard();
}

function zenithApplyIosSafeArea(win) {
  const target = win || (typeof window !== 'undefined' ? window : null);
  const pad = zenithSafeAreaFallback(target);
  const root = target && target.document && target.document.documentElement;
  if (root && root.style) {
    root.style.setProperty('--zenith-safe-top', pad.top + 'px');
    root.style.setProperty('--zenith-safe-bottom', pad.bottom + 'px');
    if (pad.top > 0) {
      root.style.setProperty('--zenith-pad-top', (pad.top + 14) + 'px');
    }
    if (pad.bottom > 0) {
      root.style.setProperty('--zenith-pad-bottom', (108 + pad.bottom) + 'px');
    }
    root.dataset.zenithStandalone = pad.standalone ? '1' : '0';
    if (pad.capacitor || (typeof zenithIsCapacitor === 'function' && zenithIsCapacitor(target))) {
      root.dataset.zenithNative = '1';
    }
  }
  zenithLockViewport(target);
  zenithBindKeyboard(target);
  return pad;
}

if (typeof module !== 'undefined' && module.exports) {
  module.exports = {
    zenithIosStandalone: zenithIosStandalone,
    zenithSafeAreaFallback: zenithSafeAreaFallback,
    zenithApplyIosSafeArea: zenithApplyIosSafeArea,
    zenithLockViewport: zenithLockViewport,
    zenithIsCapacitor: zenithIsCapacitor,
    zenithBindKeyboard: zenithBindKeyboard,
  };
}
if (typeof window !== 'undefined') {
  window.zenithIosStandalone = zenithIosStandalone;
  window.zenithSafeAreaFallback = zenithSafeAreaFallback;
  window.zenithApplyIosSafeArea = zenithApplyIosSafeArea;
  window.zenithLockViewport = zenithLockViewport;
  window.zenithIsCapacitor = zenithIsCapacitor;
  window.zenithBindKeyboard = zenithBindKeyboard;
  zenithApplyIosSafeArea(window);
  window.addEventListener('resize', function () { zenithApplyIosSafeArea(window); });
  window.addEventListener('orientationchange', function () { zenithApplyIosSafeArea(window); });
}
