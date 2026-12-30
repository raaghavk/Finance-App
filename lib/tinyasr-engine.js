/**
 * On-device TinyASR (WASM). Downloads language packs on first use and
 * caches them in Cache Storage. Audio never leaves the device.
 */
(function () {
  var CACHE_NAME = 'zenith-tinyasr-v1';
  var HF = 'https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models/';
  var PACKS = {
    hi: {
      id: 'hi',
      file: 'hi-mr-ur.tzf',
      url: HF + 'hi-mr-ur.tzf.gz',
      lang: 'hi',
      mb: 31.8,
      name: 'Hindi + English (Hinglish)'
    },
    en: {
      id: 'en',
      file: 'en-ru-uk.tzf',
      url: HF + 'en-ru-uk.tzf.gz',
      lang: 'en',
      mb: 33.4,
      name: 'English'
    }
  };
  var VAD = { url: HF + 'silero_vad.onnx.gz', mb: 1.9, file: 'silero_vad.onnx' };

  var worker = null;
  var ready = false;
  var loaded = {};
  var inflight = {};
  var pending = {};
  var seq = 0;

  function support() {
    var wasm = typeof WebAssembly === 'object' && typeof WebAssembly.instantiate === 'function';
    var workerOk = typeof Worker === 'function';
    var gzip = typeof DecompressionStream === 'function';
    var cache = typeof caches !== 'undefined';
    var audio = typeof AudioContext !== 'undefined' || typeof webkitAudioContext !== 'undefined';
    var mic = !!(typeof navigator !== 'undefined' && navigator.mediaDevices && navigator.mediaDevices.getUserMedia);
    return {
      wasm: wasm,
      worker: workerOk,
      gzip: gzip,
      cache: cache,
      audio: audio,
      mic: mic,
      ok: wasm && workerOk
    };
  }

  function workerUrl() {
    try {
      if (typeof document !== 'undefined' && document.baseURI) {
        return new URL('lib/tinyasr-worker.js', document.baseURI).href;
      }
    } catch (e) { /* ignore */ }
    return 'lib/tinyasr-worker.js';
  }

  function wasmUrls() {
    var base = '';
    try { base = document.baseURI || ''; } catch (e) { base = ''; }
    return [
      new URL('vendor/tinyasr/tinyasr-relaxed.wasm', base || location.href).href,
      new URL('vendor/tinyasr/tinyasr.wasm', base || location.href).href
    ];
  }

  function gunzip(buf) {
    var u8 = new Uint8Array(buf);
    if (u8.length < 2 || u8[0] !== 0x1f || u8[1] !== 0x8b) {
      return Promise.resolve(buf);
    }
    if (typeof DecompressionStream !== 'function') {
      return Promise.reject(new Error('This browser cannot unpack the speech model (needs gzip / iOS 16.4+).'));
    }
    return new Response(new Blob([buf]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
  }

  function openCache() {
    if (typeof caches === 'undefined') return Promise.resolve(null);
    return caches.open(CACHE_NAME).catch(function () { return null; });
  }

  function readProgress(res, expected, onProgress) {
    if (!res.body || !res.body.getReader) {
      return res.arrayBuffer();
    }
    var reader = res.body.getReader();
    var parts = [];
    var got = 0;
    var total = Number(res.headers.get('content-length')) || expected || 0;
    function pump() {
      return reader.read().then(function (chunk) {
        if (chunk.done) {
          var out = new Uint8Array(got);
          var o = 0;
          parts.forEach(function (p) { out.set(p, o); o += p.length; });
          return out.buffer;
        }
        parts.push(chunk.value);
        got += chunk.value.length;
        if (onProgress) onProgress({ phase: 'download', loaded: got, total: total || got });
        return pump();
      });
    }
    return pump();
  }

  function localModelUrl(file) {
    try {
      return new URL('vendor/tinyasr/models/' + file + '.gz', document.baseURI || location.href).href;
    } catch (e) {
      return 'vendor/tinyasr/models/' + file + '.gz';
    }
  }

  function fetchUrl(url, expected, onProgress) {
    var opts = {};
    try {
      if (/huggingface\.co/i.test(String(url))) opts.mode = 'cors';
    } catch (e) { /* same-origin */ }
    return fetch(url, opts).then(function (net) {
      if (!net.ok) throw new Error('Download failed (' + net.status + ')');
      return readProgress(net, expected, onProgress).then(function (buf) {
        return { buf: buf, cached: false, url: url };
      });
    });
  }

  function cachedFetch(url, expected, onProgress, fallbackUrl) {
    return openCache().then(function (cache) {
      var tryUrls = fallbackUrl ? [url, fallbackUrl] : [url];
      var hit = cache ? cache.match(tryUrls[0]).then(function (r) {
        if (r && r.ok) return r;
        return fallbackUrl ? cache.match(fallbackUrl) : null;
      }) : Promise.resolve(null);
      return Promise.resolve(hit).then(function (res) {
        if (res && res.ok) {
          if (onProgress) onProgress({ phase: 'cache', loaded: 1, total: 1 });
          return res.arrayBuffer().then(function (buf) {
            return { buf: buf, cached: true };
          });
        }
        var attempt = fetchUrl(tryUrls[0], expected, onProgress);
        if (tryUrls[1]) {
          attempt = attempt.catch(function () { return fetchUrl(tryUrls[1], expected, onProgress); });
        }
        return attempt.then(function (got) {
          if (cache) {
            try {
              cache.put(got.url || tryUrls[0], new Response(got.buf.slice(0), {
                headers: { 'Content-Type': 'application/octet-stream', 'Cache-Control': 'max-age=31536000' }
              }));
            } catch (e) { /* quota */ }
          }
          return got;
        });
      });
    });
  }

  function fetchWasm(onProgress) {
    var urls = wasmUrls();
    return fetch(urls[0]).then(function (r) {
      if (!r.ok) throw new Error('no relaxed');
      return r.arrayBuffer();
    }).then(function (buf) {
      if (WebAssembly.validate(new Uint8Array(buf))) return buf;
      throw new Error('invalid relaxed wasm');
    }).catch(function () {
      if (onProgress) onProgress({ phase: 'wasm', loaded: 0, total: 1 });
      return fetch(urls[1]).then(function (r) {
        if (!r.ok) throw new Error('Could not load TinyASR WASM (' + r.status + ')');
        return r.arrayBuffer();
      });
    });
  }

  function callWorker(type, payload, transfer) {
    return new Promise(function (resolve, reject) {
      if (!worker) {
        reject(new Error('TinyASR worker is not running'));
        return;
      }
      var id = ++seq;
      pending[id] = { resolve: resolve, reject: reject, type: type };
      var msg = Object.assign({ id: id, type: type }, payload || {});
      try {
        worker.postMessage(msg, transfer || []);
      } catch (err) {
        delete pending[id];
        reject(err);
      }
    });
  }

  function onWorkerMessage(ev) {
    var m = ev.data || {};
    if (m.type === 'ready') {
      ready = true;
      if (pending.init) { pending.init.resolve(); delete pending.init; }
      return;
    }
    if (m.type === 'loaded') {
      loaded[m.file] = true;
      var key = 'model:' + m.file;
      if (inflight[key]) { inflight[key].resolve(m); delete inflight[key]; }
      return;
    }
    if (m.type === 'filedone') {
      if (pending.file) { pending.file.resolve(m); delete pending.file; }
      return;
    }
    if (m.type === 'stopped') {
      if (pending.stop) { pending.stop.resolve(m); delete pending.stop; }
      return;
    }
    if (m.type === 'partial') {
      if (typeof engine._onPartial === 'function') engine._onPartial(m.text);
      return;
    }
    if (m.type === 'progress') {
      if (typeof engine._onFileProgress === 'function') engine._onFileProgress(m);
      return;
    }
    if (m.type === 'error') {
      var err = new Error(m.text || 'TinyASR error');
      ['init', 'file', 'stop'].forEach(function (k) {
        if (pending[k]) { pending[k].reject(err); delete pending[k]; }
      });
      Object.keys(inflight).forEach(function (k) {
        inflight[k].reject(err);
        delete inflight[k];
      });
    }
  }

  function ensureWorker(onProgress) {
    if (worker && ready) return Promise.resolve();
    if (pending.init) return pending.init.promise;
    var cap = support();
    if (!cap.ok) {
      return Promise.reject(new Error('On-device speech needs WebAssembly in this WebView.'));
    }
    var resolver;
    var rejecter;
    var promise = new Promise(function (res, rej) { resolver = res; rejecter = rej; });
    pending.init = { resolve: resolver, reject: rejecter, promise: promise };
    var w;
    try {
      w = new Worker(workerUrl());
    } catch (err) {
      delete pending.init;
      return Promise.reject(err);
    }
    worker = w;
    w.onmessage = onWorkerMessage;
    w.onerror = function (e) {
      var err = new Error((e && e.message) || 'TinyASR worker failed');
      if (pending.init) { pending.init.reject(err); delete pending.init; }
    };
    if (onProgress) onProgress({ phase: 'wasm', loaded: 0, total: 1 });
    return Promise.all([
      fetchWasm(onProgress),
      cachedFetch(localModelUrl(VAD.file), VAD.mb * 1e6, function (p) {
        if (onProgress) onProgress(Object.assign({ pack: 'vad' }, p));
      }, VAD.url).then(function (r) { return gunzip(r.buf); })
    ]).then(function (pair) {
      var wasm = pair[0];
      var vadBuf = pair[1];
      w.postMessage({ type: 'init', wasm: wasm, vad: vadBuf }, [wasm, vadBuf]);
      return promise;
    }).catch(function (err) {
      delete pending.init;
      throw err;
    });
  }

  function packFor(lang) {
    var code = String(lang || '').toLowerCase();
    if (code.indexOf('hi') === 0 || code === 'hinglish' || code === 'mr' || code === 'ur') return PACKS.hi;
    return PACKS.en;
  }

  function loadPack(lang, onProgress) {
    var pack = typeof lang === 'object' ? lang : packFor(lang);
    if (loaded[pack.file]) return Promise.resolve(pack);
    var key = 'model:' + pack.file;
    if (inflight[key]) return inflight[key].promise.then(function () { return pack; });
    var resolver;
    var rejecter;
    var promise = new Promise(function (res, rej) { resolver = res; rejecter = rej; });
    inflight[key] = { resolve: resolver, reject: rejecter, promise: promise };
    return ensureWorker(onProgress).then(function () {
      if (onProgress) onProgress({ phase: 'download', pack: pack.id, loaded: 0, total: pack.mb * 1e6 });
      return cachedFetch(localModelUrl(pack.file), pack.mb * 1e6, function (p) {
        if (onProgress) onProgress(Object.assign({ pack: pack.id }, p));
      }, pack.url);
    }).then(function (r) {
      if (onProgress) onProgress({ phase: 'inflate', pack: pack.id, loaded: 0, total: 1 });
      return gunzip(r.buf);
    }).then(function (buf) {
      if (onProgress) onProgress({ phase: 'load', pack: pack.id, loaded: 0, total: 1 });
      worker.postMessage({ type: 'model', file: pack.file, buf: buf }, [buf]);
      return promise.then(function () { return pack; });
    }).catch(function (err) {
      delete inflight[key];
      throw err;
    });
  }

  function decodeWavPcm16(buf) {
    var v = new DataView(buf);
    if (v.byteLength < 44) return null;
    if (v.getUint32(0, false) !== 0x52494646) return null;
    var off = 12;
    var fmt = null;
    var dataOff = 0;
    var dataLen = 0;
    while (off + 8 <= v.byteLength) {
      var id = String.fromCharCode(v.getUint8(off), v.getUint8(off + 1), v.getUint8(off + 2), v.getUint8(off + 3));
      var size = v.getUint32(off + 4, true);
      if (id === 'fmt ') {
        fmt = {
          audioFormat: v.getUint16(off + 8, true),
          channels: v.getUint16(off + 10, true),
          sampleRate: v.getUint32(off + 12, true),
          bits: v.getUint16(off + 22, true)
        };
      } else if (id === 'data') {
        dataOff = off + 8;
        dataLen = size;
        break;
      }
      off += 8 + size + (size % 2);
    }
    if (!fmt || fmt.audioFormat !== 1 || fmt.bits !== 16) return null;
    var n = Math.floor(dataLen / 2);
    var pcm = new Float32Array(n);
    for (var i = 0; i < n; i++) {
      pcm[i] = v.getInt16(dataOff + i * 2, true) / 32768;
    }
    if (fmt.channels === 2) {
      var mono = new Float32Array(Math.floor(n / 2));
      for (var j = 0; j < mono.length; j++) mono[j] = (pcm[j * 2] + pcm[j * 2 + 1]) / 2;
      pcm = mono;
    }
    if (fmt.sampleRate === 16000) return pcm;
    return resampleTo16k(pcm, fmt.sampleRate);
  }

  function resampleTo16k(input, fromRate) {
    if (fromRate === 16000) return input;
    var ratio = fromRate / 16000;
    var out = new Float32Array(Math.max(1, Math.round(input.length / ratio)));
    for (var i = 0; i < out.length; i++) {
      var t = i * ratio;
      var k = Math.floor(t);
      var f = t - k;
      var a = input[k] || 0;
      var b = input[k + 1] != null ? input[k + 1] : a;
      out[i] = a + (b - a) * f;
    }
    return out;
  }

  function decodeAudioBuffer(buf) {
    var wav = decodeWavPcm16(buf);
    if (wav) return Promise.resolve(wav);
    var AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return Promise.reject(new Error('Cannot decode audio in this WebView'));
    var tmp = new AC();
    return tmp.decodeAudioData(buf.slice(0)).then(function (decoded) {
      tmp.close();
      var ch0 = decoded.getChannelData(0);
      var copy = new Float32Array(ch0.length);
      copy.set(ch0);
      if (decoded.sampleRate === 16000) return copy;
      var Offline = window.OfflineAudioContext || window.webkitOfflineAudioContext;
      if (!Offline) return resampleTo16k(copy, decoded.sampleRate);
      var frames = Math.max(1, Math.ceil(decoded.duration * 16000));
      var off = new Offline(1, frames, 16000);
      var src = off.createBufferSource();
      src.buffer = decoded;
      src.connect(off.destination);
      src.start();
      return off.startRendering().then(function (rend) {
        return rend.getChannelData(0).slice();
      });
    }).catch(function (err) {
      try { tmp.close(); } catch (e) { /* ignore */ }
      throw err;
    });
  }

  function transcribePcm(pcm, opts) {
    opts = opts || {};
    var lang = opts.lang || 'en';
    var t0 = typeof performance !== 'undefined' ? performance.now() : Date.now();
    return loadPack(lang, opts.onProgress).then(function (pack) {
      engine._onFileProgress = opts.onProgress
        ? function (p) { opts.onProgress({ phase: 'transcribe', loaded: p.done, total: 1 }); }
        : null;
      pending.file = null;
      return new Promise(function (resolve, reject) {
        pending.file = { resolve: resolve, reject: reject };
        worker.postMessage({ type: 'file', file: pack.file, lang: pack.lang, x: pcm }, [pcm.buffer]);
      });
    }).then(function (m) {
      var ms = (typeof performance !== 'undefined' ? performance.now() : Date.now()) - t0;
      return {
        transcript: (m && m.text) || '',
        lang: (m && m.lang) || packFor(lang).lang,
        ms: (m && m.ms) || ms,
        rtf: m && m.rtf,
        engine: 'tinyasr',
        onDevice: true
      };
    });
  }

  function transcribeArrayBuffer(buf, opts) {
    return decodeAudioBuffer(buf).then(function (pcm) {
      return transcribePcm(pcm, opts);
    });
  }

  var mic = null;

  function scriptProcessorFallback(ctx, stream, onChunk) {
    var src = ctx.createMediaStreamSource(stream);
    var proc = ctx.createScriptProcessor(4096, 1, 1);
    var mute = ctx.createGain();
    mute.gain.value = 0;
    var ratio = ctx.sampleRate / 16000;
    var acc = [];
    var t = 0;
    proc.onaudioprocess = function (ev) {
      var input = ev.inputBuffer.getChannelData(0);
      while (t < input.length - 1) {
        var k = Math.floor(t);
        var f = t - k;
        var a = input[k];
        var b = input[k + 1];
        acc.push(a + (b - a) * f);
        t += ratio;
      }
      t -= input.length;
      if (acc.length >= 640) {
        var o = Float32Array.from(acc);
        acc = [];
        onChunk(o);
      }
    };
    src.connect(proc);
    proc.connect(mute);
    mute.connect(ctx.destination);
    return { src: src, proc: proc, mute: mute };
  }

  function startMic(opts) {
    opts = opts || {};
    var cap = support();
    if (!cap.mic) return Promise.reject(new Error('Microphone is not available in this WebView.'));
    var lang = opts.lang || 'hi';
    engine._onPartial = opts.onPartial || null;
    return loadPack(lang, opts.onProgress).then(function (pack) {
      return navigator.mediaDevices.getUserMedia({
        audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true }
      }).then(function (stream) {
        var AC = window.AudioContext || window.webkitAudioContext;
        var ctx = new AC();
        worker.postMessage({ type: 'start', file: pack.file, lang: pack.lang });
        var nodes = scriptProcessorFallback(ctx, stream, function (x) {
          worker.postMessage({ type: 'audio', x: x }, [x.buffer]);
        });
        if (ctx.state === 'suspended') ctx.resume();
        mic = { stream: stream, ctx: ctx, nodes: nodes, pack: pack, started: Date.now() };
        return { pack: pack };
      });
    });
  }

  function stopMic() {
    if (!mic) return Promise.resolve({ transcript: '', engine: 'tinyasr', onDevice: true, ms: 0 });
    var started = mic.started;
    try {
      mic.stream.getTracks().forEach(function (t) { t.stop(); });
      if (mic.nodes && mic.nodes.proc) mic.nodes.proc.disconnect();
      if (mic.ctx) mic.ctx.close();
    } catch (e) { /* ignore */ }
    mic = null;
    return new Promise(function (resolve, reject) {
      pending.stop = { resolve: resolve, reject: reject };
      worker.postMessage({ type: 'stop' });
      setTimeout(function () {
        if (pending.stop) {
          pending.stop.resolve({ text: '' });
          delete pending.stop;
        }
      }, 8000);
    }).then(function (m) {
      return {
        transcript: (m && m.text) || '',
        engine: 'tinyasr',
        onDevice: true,
        ms: Date.now() - started
      };
    });
  }

  var engine = {
    support: support,
    packs: PACKS,
    load: loadPack,
    ensure: ensureWorker,
    transcribePcm: transcribePcm,
    transcribeArrayBuffer: transcribeArrayBuffer,
    startMic: startMic,
    stopMic: stopMic,
    isReady: function () { return ready; },
    isPackLoaded: function (lang) { return !!loaded[packFor(lang).file]; }
  };

  if (typeof globalThis !== 'undefined') {
    globalThis.TinyASREngine = engine;
  }
  if (typeof module === 'object' && module.exports) module.exports = engine;
})();
