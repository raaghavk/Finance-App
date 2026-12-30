/**
 * Parse amount + payee/category + payment from voice / OCR text
 * (English, Hindi, Hinglish).
 */
(function () {
  var DEVANAGARI_DIGITS = { '०': '0', '१': '1', '२': '2', '३': '3', '४': '4', '५': '5', '६': '6', '७': '7', '८': '8', '९': '9' };

  var NUM = {
    zero: 0, ek: 1, one: 1, do: 2, two: 2, teen: 3, three: 3, char: 4, chaar: 4, four: 4,
    paanch: 5, panch: 5, five: 5, chhe: 6, che: 6, chhah: 6, six: 6, saat: 7, sat: 7, seven: 7,
    aath: 8, ath: 8, eight: 8, nau: 9, nine: 9, das: 10, dus: 10, ten: 10,
    gyarah: 11, gyaarah: 11, eleven: 11, barah: 12, baarah: 12, twelve: 12,
    terah: 13, thirteen: 13, chaudah: 14, chaudha: 14, fourteen: 14,
    pandrah: 15, pandrah: 15, fifteen: 15, solah: 16, sixteen: 16,
    satrah: 17, seventeen: 17, atharah: 18, athra: 18, eighteen: 18, unnis: 19, nineteen: 19,
    bees: 20, twenty: 20, tees: 30, thirty: 30, chalis: 40, chaalis: 40, forty: 40,
    pachaas: 50, pachas: 50, pachaas: 50, fifty: 50, saath: 60, sixty: 60,
    sattar: 70, seventy: 70, assi: 80, eighty: 80, nabbe: 90, ninety: 90,
    'एक': 1, 'दो': 2, 'तीन': 3, 'चार': 4, 'पाँच': 5, 'पांच': 5, 'छह': 6, 'छे': 6,
    'सात': 7, 'आठ': 8, 'नौ': 9, 'दस': 10, 'बीस': 20, 'तीस': 30, 'चालीस': 40,
    'पचास': 50, 'साठ': 60, 'सत्तर': 70, 'अस्सी': 80, 'नब्बे': 90
  };

  var SCALE = {
    sau: 100, so: 100, hundred: 100, hazaar: 1000, hazar: 1000, hazaar: 1000,
    thousand: 1000, lakh: 100000, lac: 100000,
    // TinyASR often hears Hindi "sau" (100) as "saal" / "साल"
    saal: 100, sal: 100,
    'सौ': 100, 'साल': 100, 'हजार': 1000, 'हज़ार': 1000, 'लाख': 100000
  };

  var FRACTION = {
    sawa: 1.25, savaa: 1.25, sawaa: 1.25, savva: 1.25,
    dedh: 1.5, dearh: 1.5, deidh: 1.5,
    dhai: 2.5, adhai: 2.5,
    paune: 0.75,
    'सवा': 1.25, 'डेढ़': 1.5, 'ढाई': 2.5, 'पौने': 0.75
  };

  var FILLER = {
    ka: 1, ki: 1, ke: 1, ko: 1, mein: 1, me: 1, mai: 1, pe: 1, par: 1,
    on: 1, for: 1, of: 1, a: 1, an: 1, the: 1, and: 1, se: 1, with: 1,
    rupees: 1, rupee: 1, rupaye: 1, rupya: 1, rs: 1, inr: 1, only: 1,
    spent: 1, spend: 1, paid: 1, pay: 1, paying: 1, aaj: 1, today: 1,
    kal: 1, yesterday: 1, hai: 1, hain: 1, tha: 1, thi: 1, please: 1,
    mein: 1, mean: 1,
    'का': 1, 'की': 1, 'के': 1, 'को': 1, 'में': 1, 'पे': 1, 'से': 1, 'मीन': 1,
    'रुपये': 1, 'रुपए': 1, 'रुपया': 1, 'आज': 1, 'कल': 1, 'है': 1
  };

  var PAYMENTS = [
    { needles: ['credit card', 'debit card', 'card', 'visa', 'mastercard', 'कार्ड'], payment: 'Card', accountId: 'card' },
    { needles: ['google pay', 'phone pe', 'phonepe', 'gpay', 'paytm', 'bhim', 'upi', 'yupi', 'यूपीआई'], payment: 'UPI', accountId: 'bank' },
    { needles: ['cash', 'nakad', 'nagd', 'नकद', 'कैश', 'क्रैश', 'crash'], payment: 'Cash', accountId: 'cash' }
  ];

  function containsNeedle(text, needle) {
    var t = String(text || '');
    var n = String(needle || '');
    if (!n) return false;
    if (/[ऀ-ॿ]/.test(n)) return t.indexOf(n) >= 0;
    var escaped = n.replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replace(/\\s\+/g, '\\s+');
    return new RegExp('\\b' + escaped + '\\b', 'i').test(t);
  }

  function paymentHit(token) {
    var w = String(token || '');
    for (var i = 0; i < PAYMENTS.length; i++) {
      var needles = PAYMENTS[i].needles;
      for (var j = 0; j < needles.length; j++) {
        if (containsNeedle(w, needles[j]) || w === needles[j]) return PAYMENTS[i];
      }
    }
    return null;
  }

  var CATEGORIES = [
    { id: 'fuel', keys: ['diesel', 'petrol', 'fuel', 'fastag', 'gas station', 'petrol pump', 'डीजल', 'पेट्रोल', 'फ्यूल'] },
    { id: 'chai', keys: ['chai', 'coffee', 'tea', 'cafe', 'cappuccino', 'latte', 'चाय', 'कॉफी', 'कॉफ़ी'] },
    { id: 'tiffin', keys: ['zomato', 'swiggy', 'tiffin', 'lunchbox', 'ज़ोमैटो', 'स्वाइगी'] },
    { id: 'dining', keys: ['lunch', 'dinner', 'breakfast', 'restaurant', 'dining', 'pizza', 'burger', 'dosa', 'meal', 'लंच', 'डिनर'] },
    { id: 'kirana', keys: ['kirana', 'grocery', 'groceries', 'sabzi', 'vegetables', 'किराना', 'सब्जी'] },
    { id: 'auto', keys: ['auto', 'rickshaw', 'rapido', 'ऑटो', 'रिक्शा'] },
    { id: 'cab', keys: ['uber', 'ola', 'cab', 'taxi', 'ola', 'कैब', 'टैक्सी'] },
    { id: 'metro', keys: ['metro', 'bus', 'train', 'local', 'मेट्रो', 'बस'] },
    { id: 'rent', keys: ['rent', 'kiraya', 'किराया'] },
    { id: 'health', keys: ['medicine', 'medicines', 'medical', 'pharmacy', 'doctor', 'hospital', 'clinic', 'दवा', 'दवाई'] },
    { id: 'shopping', keys: ['shopping', 'amazon', 'flipkart', 'myntra', 'clothes', 'शॉपिंग'] },
    { id: 'entertainment', keys: ['movie', 'pvr', 'netflix', 'cinema', 'movie', 'फिल्म'] },
    { id: 'broadband', keys: ['wifi', 'broadband', 'internet', 'jio fiber', 'airtel fiber', 'ब्रॉडबैंड'] },
    { id: 'electricity', keys: ['electricity', 'bijli', 'power bill', 'बिजली'] },
    { id: 'lpg', keys: ['lpg', 'cylinder', 'gas bill', 'एलपीजी'] },
    { id: 'puja', keys: ['puja', 'pooja', 'temple', 'पूजा'] },
    { id: 'travel', keys: ['flight', 'airline', 'visa', 'hotel', 'hostel', 'trip', 'travel', 'फ्लाइट', 'होटल'] }
  ];

  function foldDigits(s) {
    return String(s || '').replace(/[०-९]/g, function (ch) { return DEVANAGARI_DIGITS[ch] || ch; });
  }

  function todayISO() {
    if (typeof globalThis !== 'undefined' && typeof globalThis.todayISO === 'function') {
      return globalThis.todayISO();
    }
    var d = new Date();
    var m = String(d.getMonth() + 1).padStart(2, '0');
    var day = String(d.getDate()).padStart(2, '0');
    return d.getFullYear() + '-' + m + '-' + day;
  }

  function shiftISO(iso, days) {
    var p = String(iso || todayISO()).split('-');
    var d = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
    d.setDate(d.getDate() + days);
    var m = String(d.getMonth() + 1).padStart(2, '0');
    var day = String(d.getDate()).padStart(2, '0');
    return d.getFullYear() + '-' + m + '-' + day;
  }

  function titleCase(s) {
    s = String(s || '').replace(/^[\s,.-]+|[\s,.-]+$/g, '');
    if (!s) return '';
    return s.charAt(0).toUpperCase() + s.slice(1);
  }

  function tokenize(raw) {
    var s = foldDigits(raw)
      .replace(/₹/g, ' ')
      .replace(/[.,;:!?]/g, ' ')
      .replace(/[|/\\]+/g, ' ')
      .replace(/\s+/g, ' ')
      .trim();
    return s ? s.split(' ') : [];
  }

  function normToken(w) {
    return String(w || '').toLowerCase().replace(/[’']/g, '');
  }

  function parseSpokenAmount(tokens) {
    var total = 0;
    var current = 0;
    var used = {};
    var i = 0;
    var n = tokens.length;
    while (i < n) {
      var w = normToken(tokens[i]);
      if (FRACTION[w] != null && i + 1 < n && SCALE[normToken(tokens[i + 1])] != null) {
        current += FRACTION[w] * SCALE[normToken(tokens[i + 1])];
        used[i] = 1;
        used[i + 1] = 1;
        i += 2;
        continue;
      }
      if (NUM[w] != null) {
        var val = NUM[w];
        if (i + 1 < n && SCALE[normToken(tokens[i + 1])] != null) {
          var sc = SCALE[normToken(tokens[i + 1])];
          if (sc >= 1000) {
            total += (current + val) * sc;
            current = 0;
          } else {
            current += val * sc;
          }
          used[i] = 1;
          used[i + 1] = 1;
          i += 2;
          continue;
        }
        current += val;
        used[i] = 1;
        i += 1;
        continue;
      }
      if (SCALE[w] != null && w !== 'so') {
        var sc2 = SCALE[w];
        if (sc2 >= 1000) {
          total += (current || 1) * sc2;
          current = 0;
        } else {
          current = current ? current : sc2;
          if (current < sc2) current = sc2;
        }
        used[i] = 1;
        i += 1;
        continue;
      }
      i += 1;
    }
    var amount = total + current;
    if (!amount || amount <= 0) return { amount: null, used: {} };
    return { amount: amount, used: used };
  }

  function parseNumericAmount(text) {
    var s = foldDigits(text);
    var k = s.match(/(\d+(?:\.\d+)?)\s*k\b/i);
    if (k) {
      var kn = Number(k[1]) * 1000;
      if (kn > 0) return kn;
    }
    var western = s.match(/(\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?)/);
    if (western) {
      var n = Number(western[1].replace(/,/g, ''));
      if (n > 0) return n;
    }
    var indian = s.match(/(\d{1,3}(?:,\d{2}){2,}(?:\.\d{1,2})?)/);
    if (indian) {
      var n2 = Number(indian[1].replace(/,/g, ''));
      if (n2 > 0) return n2;
    }
    var plain = s.match(/(?:₹|rs\.?|inr)?\s*(\d+(?:\.\d{1,2})?)/i);
    if (plain) {
      var n3 = Number(plain[1]);
      if (n3 > 0 && n3 < 100000000) return n3;
    }
    return null;
  }

  function detectPayment(text) {
    for (var i = 0; i < PAYMENTS.length; i++) {
      var needles = PAYMENTS[i].needles;
      for (var j = 0; j < needles.length; j++) {
        if (containsNeedle(text, needles[j])) return PAYMENTS[i];
      }
    }
    return { payment: null, accountId: null };
  }

  function matchedKey(text, keys) {
    var raw = String(text || '');
    var lower = raw.toLowerCase();
    for (var j = 0; j < keys.length; j++) {
      var k = keys[j];
      if (/[ऀ-ॿ]/.test(k)) {
        if (raw.indexOf(k) >= 0) return k;
      } else if (lower.indexOf(String(k).toLowerCase()) >= 0) {
        return k;
      }
    }
    return keys[0];
  }

  function detectCategory(text) {
    var lower = String(text || '').toLowerCase();
    for (var i = 0; i < CATEGORIES.length; i++) {
      var keys = CATEGORIES[i].keys;
      for (var j = 0; j < keys.length; j++) {
        if (lower.indexOf(keys[j]) >= 0) return CATEGORIES[i];
      }
    }
    return null;
  }

  function detectKind(text) {
    if (/\b(travel|trip|flight|hotel|visa|holiday|यात्रा|ट्रिप|फ्लाइट|होटल)\b/i.test(text)) return 'Travel';
    return 'Everyday';
  }

  function detectDate(text, base) {
    var today = base || todayISO();
    if (/\b(kal|yesterday|कल)\b/i.test(text)) return shiftISO(today, -1);
    return today;
  }

  function leftoverMerchant(tokens, used, raw, category) {
    var parts = [];
    for (var i = 0; i < tokens.length; i++) {
      if (used[i]) continue;
      var w = normToken(tokens[i]);
      if (!w) continue;
      if (FILLER[w] || FILLER[tokens[i]]) continue;
      if (/^\d+(\.\d+)?k?$/.test(w)) continue;
      if (paymentHit(w) || paymentHit(tokens[i])) continue;
      parts.push(tokens[i]);
    }
    var joined = parts.join(' ').replace(/\s+/g, ' ').trim();
    if (category) {
      var keys = category.keys;
      var stripped = joined;
      for (var k = 0; k < keys.length; k++) {
        var key = keys[k];
        if (/[ऀ-ॿ]/.test(key)) stripped = stripped.split(key).join(' ');
        else {
          var re = new RegExp('\\b' + key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '\\b', 'ig');
          stripped = stripped.replace(re, ' ');
        }
      }
      stripped = stripped.replace(/\s+/g, ' ').trim();
      if (!stripped) return titleCase(matchedKey(raw, keys));
      joined = stripped;
    }
    return titleCase(joined);
  }

  function parseVoiceExpense(text, opts) {
    opts = opts || {};
    var raw = String(text || '').replace(/\s+/g, ' ').trim();
    if (!raw) {
      return {
        amount: null, merchant: '', payee: '', transcript: '',
        categoryId: null, accountId: null, payment: null,
        kind: 'Everyday', date: opts.date || todayISO(), location: '', notes: ''
      };
    }

    var payment = detectPayment(raw);
    var category = detectCategory(raw);
    var kind = detectKind(raw);
    var date = detectDate(raw, opts.date);
    var tokens = tokenize(raw);
    var spoken = parseSpokenAmount(tokens);
    var amount = spoken.amount;
    if (amount == null) amount = parseNumericAmount(raw);

    var used = spoken.used || {};
    var merchant = leftoverMerchant(tokens, used, raw, category);
    if (!merchant) {
      var cleaned = foldDigits(raw)
        .replace(/₹/g, ' ')
        .replace(/\b(\d[\d,]*(?:\.\d{1,2})?)\s*k?\b/gi, ' ')
        .replace(/\b(aaj|kal|today|yesterday|spent|spend|paid|pay|on|for|pe|rupees?|rs|inr|ka|ki|ke|mein|me|cash|upi|card|नकद|कैश|यूपीआई|कार्ड)\b/gi, ' ')
        .replace(/\s+/g, ' ')
        .trim();
      merchant = titleCase(cleaned);
    }

    var categoryId = category ? category.id : null;
    if (!categoryId && /\b(chai|coffee|tea|चाय)\b/i.test(merchant)) categoryId = 'chai';

    var accountId = payment.accountId;
    if (opts.accounts && accountId) {
      var ids = {};
      opts.accounts.forEach(function (a) { ids[a.id] = 1; });
      if (accountId === 'bank' && ids.idfc) accountId = 'idfc';
      if (!ids[accountId]) {
        if (payment.payment === 'Cash' && ids.cash) accountId = 'cash';
        else if (payment.payment === 'Card' && ids.card) accountId = 'card';
        else if (ids.bank) accountId = 'bank';
        else if (ids.idfc) accountId = 'idfc';
      }
    }

    return {
      amount: amount,
      merchant: merchant,
      payee: merchant,
      transcript: raw,
      categoryId: categoryId,
      category: categoryId,
      accountId: accountId,
      payment: payment.payment,
      kind: kind,
      date: date,
      location: '',
      notes: raw
    };
  }

  function parseExpenseUtterance(text) {
    var parsed = parseVoiceExpense(text);
    return {
      amount: parsed.amount,
      merchant: parsed.merchant,
      transcript: parsed.transcript,
      payee: parsed.payee,
      categoryId: parsed.categoryId,
      accountId: parsed.accountId,
      payment: parsed.payment,
      kind: parsed.kind,
      date: parsed.date
    };
  }

  function parseReceiptText(text) {
    var raw = String(text || '');
    var amounts = [];
    var re = /(?:₹|rs\.?\s*)(\d{1,3}(?:,\d{2,3})+|\d+)(?:\.(\d{1,2}))?/gi;
    var m;
    while ((m = re.exec(raw))) {
      var n = Number(m[1].replace(/,/g, '') + (m[2] ? '.' + m[2] : ''));
      if (n > 0 && n < 10000000) amounts.push(n);
    }
    if (!amounts.length) {
      return parseExpenseUtterance(raw);
    }
    var amount = Math.max.apply(null, amounts);
    var lines = raw.split(/\n+/).map(function (l) { return l.trim(); }).filter(Boolean);
    var merchant = '';
    for (var i = 0; i < Math.min(lines.length, 6); i++) {
      if (/total|amount|gst|invoice|tax|qty|rate/i.test(lines[i])) continue;
      if (/\d/.test(lines[i]) && lines[i].length < 4) continue;
      merchant = lines[i].slice(0, 48);
      break;
    }
    return { amount: amount, merchant: merchant, transcript: raw };
  }

  var api = {
    parseExpenseUtterance: parseExpenseUtterance,
    parseVoiceExpense: parseVoiceExpense,
    parseReceiptText: parseReceiptText
  };
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (typeof globalThis !== 'undefined') Object.assign(globalThis, api);
})();
