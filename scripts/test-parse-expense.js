'use strict';

const assert = require('assert');
const parse = require('../lib/parse-expense');

function voice(text) {
  return parse.parseVoiceExpense(text, { date: '2026-12-30' });
}

const zomato = parse.parseExpenseUtterance('Zomato pe 349');
assert.strictEqual(zomato.amount, 349);
assert.strictEqual(zomato.merchant, 'Zomato');

const chai = parse.parseExpenseUtterance('spent 200 on chai');
assert.strictEqual(chai.amount, 200);
assert.match(chai.merchant, /chai/i);

const lunch = parse.parseExpenseUtterance('Aaj lunch pe 150');
assert.strictEqual(lunch.amount, 150);
assert.match(lunch.merchant, /lunch/i);

const receipt = parse.parseReceiptText('THE HAZELNUT FACTORY\nVaranasi\nTotal Rs 670.00\nGST 12');
assert.strictEqual(receipt.amount, 670);
assert.match(receipt.merchant, /HAZELNUT/i);

const empty = parse.parseExpenseUtterance('');
assert.strictEqual(empty.amount, null);

const cases = [
  {
    text: '₹500 diesel, cash',
    amount: 500, categoryId: 'fuel', payment: 'Cash', accountId: 'cash', kind: 'Everyday'
  },
  {
    text: '500 rs diesel cash',
    amount: 500, categoryId: 'fuel', payment: 'Cash', accountId: 'cash'
  },
  {
    text: 'paanch sau ka diesel cash mein',
    amount: 500, categoryId: 'fuel', payment: 'Cash', accountId: 'cash'
  },
  {
    text: '1.5k uber upi',
    amount: 1500, categoryId: 'cab', payment: 'UPI', accountId: 'bank'
  },
  {
    text: 'spent 200 on chai',
    amount: 200, categoryId: 'chai'
  },
  {
    text: 'Zomato pe 349',
    amount: 349, categoryId: 'tiffin'
  },
  {
    text: 'Aaj lunch pe 150',
    amount: 150, categoryId: 'dining', date: '2026-12-30'
  },
  {
    text: 'पाँच सौ का डीजल कैश में',
    amount: 500, categoryId: 'fuel', payment: 'Cash', accountId: 'cash'
  },
  {
    text: 'do sau chai',
    amount: 200, categoryId: 'chai'
  },
  {
    text: 'teen sau zomato upi',
    amount: 300, categoryId: 'tiffin', payment: 'UPI'
  },
  {
    text: 'paid 2500 rent card',
    amount: 2500, categoryId: 'rent', payment: 'Card', accountId: 'card'
  },
  {
    text: 'sawa sau petrol',
    amount: 125, categoryId: 'fuel'
  },
  {
    text: 'dedh hazaar shopping card se',
    amount: 1500, categoryId: 'shopping', payment: 'Card'
  },
  {
    text: '80 coffee',
    amount: 80, categoryId: 'chai'
  },
  {
    text: 'two hundred metro upi',
    amount: 200, categoryId: 'metro', payment: 'UPI'
  },
  {
    text: '2k diesel travel cash',
    amount: 2000, categoryId: 'fuel', payment: 'Cash', kind: 'Travel'
  },
  {
    text: 'पचास रुपये चाय',
    amount: 50, categoryId: 'chai'
  },
  {
    text: '₹1,500 amazon card',
    amount: 1500, categoryId: 'shopping', payment: 'Card'
  },
  {
    text: '500 rupees diesel cash...',
    amount: 500, categoryId: 'fuel', payment: 'Cash'
  },
  {
    text: '500 का डीजल क्रैश में.',
    amount: 500, categoryId: 'fuel', payment: 'Cash'
  },
  {
    text: 'पाँच साल का डीजल कैश मीन.',
    amount: 500, categoryId: 'fuel', payment: 'Cash'
  }
];

assert.ok(cases.length >= 15, 'need at least 15 parser phrases');

cases.forEach(function (c) {
  const got = voice(c.text);
  const label = JSON.stringify(c.text);
  assert.strictEqual(got.amount, c.amount, label + ' amount: ' + got.amount);
  if (c.categoryId) assert.strictEqual(got.categoryId, c.categoryId, label + ' category: ' + got.categoryId);
  if (c.payment) assert.strictEqual(got.payment, c.payment, label + ' payment: ' + got.payment);
  if (c.accountId) assert.strictEqual(got.accountId, c.accountId, label + ' account: ' + got.accountId);
  if (c.kind) assert.strictEqual(got.kind, c.kind, label + ' kind: ' + got.kind);
  if (c.date) assert.strictEqual(got.date, c.date, label + ' date: ' + got.date);
  assert.strictEqual(got.date, c.date || '2026-12-30');
});

const kal = voice('kal 400 medicines cash');
assert.strictEqual(kal.amount, 400);
assert.strictEqual(kal.categoryId, 'health');
assert.strictEqual(kal.date, '2026-12-29');

console.log('ok — parse expense utterance + receipt text + ' + cases.length + ' voice phrases');
