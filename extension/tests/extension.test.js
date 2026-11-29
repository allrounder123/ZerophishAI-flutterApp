'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const extensionRoot = path.resolve(__dirname, '..');

function loadServiceWorker({ fetchResponse } = {}) {
  let handler;
  const requests = [];
  const context = {
    AbortSignal,
    URL,
    chrome: {
      runtime: {
        id: 'test-extension',
        onMessage: {
          addListener(listener) {
            handler = listener;
          },
        },
      },
      storage: {
        local: {
          async get() {
            return { zp_token: 'existing-token' };
          },
        },
      },
    },
    fetch: async (url, options) => {
      requests.push({ url, options });
      return fetchResponse
        ? fetchResponse(url, options)
        : {
            ok: true,
            async json() {
              return {
                id: 12,
                content: 'From: sender@example.test\nSubject: verify\nBody:\nHello',
                scan_type: 'Email',
                risk_score: 83,
                result: 'High Risk',
                details: 'Urgent credential request detected.',
              };
            },
          };
    },
    console,
  };
  vm.runInNewContext(
    fs.readFileSync(path.join(extensionRoot, 'service_worker.js'), 'utf8'),
    context,
    { filename: 'service_worker.js' },
  );
  return {
    requests,
    async send(message, sender) {
      return new Promise((resolve) => {
        const keepChannel = handler(message, sender, resolve);
        if (keepChannel === false) resolve({ ignored: true });
      });
    },
  };
}

class MockElement {
  constructor(tagName = 'div', owner = null) {
    this.tagName = tagName.toUpperCase();
    this.owner = owner;
    this.children = [];
    this.parentElement = null;
    this.isConnected = false;
    this.attributes = new Map();
    this.dataset = {};
    this.style = {};
    this.listeners = new Map();
    this.innerText = '';
    this.textContent = '';
    this.className = '';
    this.id = '';
  }

  appendChild(child) {
    if (child.parentElement) child.remove();
    child.parentElement = this;
    child.setConnected(this.isConnected);
    this.children.push(child);
    return child;
  }

  setConnected(isConnected) {
    this.isConnected = isConnected;
    for (const child of this.children) child.setConnected(isConnected);
  }

  append(...children) {
    for (const child of children) this.appendChild(child);
  }

  insertBefore(child, reference) {
    if (child.parentElement) child.remove();
    child.parentElement = this;
    child.setConnected(this.isConnected);
    const index = this.children.indexOf(reference);
    this.children.splice(index < 0 ? this.children.length : index, 0, child);
  }

  remove() {
    if (!this.parentElement) return;
    const siblings = this.parentElement.children;
    siblings.splice(siblings.indexOf(this), 1);
    this.parentElement = null;
    this.isConnected = false;
  }

  setAttribute(name, value) {
    this.attributes.set(name, value);
  }

  getAttribute(name) {
    if (name === 'data-message-id') return 'thread-1';
    return this.attributes.get(name) ?? null;
  }

  getClientRects() {
    return this.isConnected ? [{}] : [];
  }

  addEventListener(name, callback) {
    this.listeners.set(name, callback);
  }

  async click() {
    return this.listeners.get('click')?.();
  }

  querySelector(selector) {
    return this.find((node) => {
      if (selector === '[data-role="title"]') {
        return node.dataset.role === 'title';
      }
      if (selector === '[data-role="score"]') {
        return node.dataset.role === 'score';
      }
      if (selector === '[data-role="details"]') {
        return node.dataset.role === 'details';
      }
      if (selector === '[data-role="spinner"]') {
        return node.dataset.role === 'spinner';
      }
      return false;
    });
  }

  querySelectorAll(selector) {
    if (selector === '.adn, [data-message-id]') {
      return this.owner?.messages ?? [];
    }
    if (selector === 'a[href]') return this.links ?? [];
    return [];
  }

  find(predicate) {
    for (const child of this.children) {
      if (predicate(child)) return child;
      const nested = child.find(predicate);
      if (nested) return nested;
    }
    return null;
  }
}

function loadContentScript(hostname = 'mail.google.com') {
  const html = new MockElement('html');
  html.isConnected = true;
  const main = new MockElement('main');
  const toolbar = new MockElement('div');
  const subject = new MockElement('h2');
  subject.innerText = 'Verify your account';
  const message = new MockElement('div');
  const sender = new MockElement('span');
  sender.setAttribute('email', 'alerts@example.test');
  const body = new MockElement('div');
  body.innerText = 'Open this link to restore access.';
  body.links = [
    { innerText: 'Restore access', href: 'https://lookalike.example/login' },
  ];
  main.append(toolbar, subject, message);
  message.append(sender, body);
  main.messages = [message];
  main.querySelector = (selector) => {
    if (
      selector === 'h2.hP' ||
      selector === 'h2[data-thread-perm-id]' ||
      selector === 'h1[title]' ||
      selector === 'h2[title]' ||
      selector === '[data-testid="message-subject"]' ||
      selector === 'h1' ||
      selector === 'h2'
    ) {
      return subject;
    }
    if (
      selector === '[gh="mtb"]' ||
      selector === '[role="toolbar"]' ||
      selector === '[data-testid="message-toolbar"]'
    ) {
      return toolbar;
    }
    if (
      selector === '[aria-label="Message body"]' ||
      selector === '[data-testid="message-body"]' ||
      selector === '.allowTextSelection' ||
      selector === '[role="document"]'
    ) {
      return body;
    }
    if (selector === '[email]' || selector === '[data-testid="sender-name"]') {
      return sender;
    }
    return null;
  };
  main.querySelectorAll = (selector) =>
    selector === '.adn, [data-message-id]' ? main.messages : [];
  message.querySelector = (selector) => {
    if (selector === '.a3s.aiL' || selector === '.a3s') return body;
    if (selector === '.gD[email]') return sender;
    return null;
  };
  body.closest = () => main;
  body.setAttribute('aria-label', 'Message body');
  html.appendChild(main);

  let observerCallback;
  const sentMessages = [];
  const document = {
    documentElement: html,
    querySelector(selector) {
      return selector === '[role="main"]' ? main : null;
    },
    getElementById(id) {
      return html.find((node) => node.id === id);
    },
    createElement(tagName) {
      return new MockElement(tagName, document);
    },
  };
  const context = {
    document,
    window: {
      location: {
        hostname,
        hash: '#inbox/thread-1',
      },
      requestAnimationFrame(callback) {
        callback();
      },
      addEventListener() {},
    },
    chrome: {
      runtime: {
        onMessage: { addListener() {} },
        async sendMessage(messagePayload) {
          sentMessages.push(messagePayload);
          return {
            ok: true,
            data: {
              result: 'High Risk',
              risk_score: 83,
              details: 'Urgent credential request detected.',
            },
          };
        },
      },
    },
    MutationObserver: class {
      constructor(callback) {
        observerCallback = callback;
      }

      observe() {}
    },
    WeakMap,
    Set,
    Array,
    Boolean,
    Number,
    String,
    Error,
    console,
  };
  vm.runInNewContext(
    fs.readFileSync(path.join(extensionRoot, 'content.js'), 'utf8'),
    context,
    { filename: 'content.js' },
  );
  return { document, toolbar, subject, body, sentMessages, observer: () => observerCallback };
}

test('manifest references existing MV3 scripts, pages and correctly sized icons', () => {
  const manifest = JSON.parse(
    fs.readFileSync(path.join(extensionRoot, 'manifest.json'), 'utf8'),
  );
  assert.equal(manifest.manifest_version, 3);
  assert.equal(manifest.background.service_worker, 'service_worker.js');
  for (const file of [
    manifest.action.default_popup,
    manifest.background.service_worker,
    ...manifest.content_scripts.flatMap((script) => script.js),
    ...Object.values(manifest.icons),
    ...Object.values(manifest.action.default_icon),
  ]) {
    assert.ok(fs.existsSync(path.join(extensionRoot, file)), `missing ${file}`);
  }
  for (const size of [16, 48, 128]) {
    const icon = fs.readFileSync(
      path.join(extensionRoot, `icons/icon${size}.png`),
    );
    assert.equal(icon.toString('hex', 12, 16), '49484452');
    assert.equal(icon.readUInt32BE(16), size);
    assert.equal(icon.readUInt32BE(20), size);
  }
});

test('email content reaches the existing email scan API only from a supported mail tab', async () => {
  const worker = loadServiceWorker();
  const email = 'From: sender@example.test\nSubject: verify\nBody:\nHello';
  const result = await worker.send(
    { type: 'ZEROPHISH_SCAN_EMAIL', content: email },
    { tab: { url: 'https://mail.google.com/mail/u/0/#inbox/1' } },
  );

  assert.equal(result.ok, true);
  assert.equal(result.data.result, 'High Risk');
  assert.equal(worker.requests.length, 1);
  assert.equal(worker.requests[0].url, 'http://127.0.0.1:8000/api/scan');
  assert.equal(worker.requests[0].options.headers.Authorization, 'Bearer existing-token');
  assert.deepEqual(JSON.parse(worker.requests[0].options.body), {
    content: email,
    scan_type: 'Email',
  });

  const rejected = await worker.send(
    { type: 'ZEROPHISH_SCAN_EMAIL', content: email },
    { tab: { url: 'https://example.test/mail' } },
  );
  assert.equal(rejected.ok, false);
  assert.equal(worker.requests.length, 1);
});

test('the popup URL scanner still reaches POST /api/scan with scan_type URL', async () => {
  const worker = loadServiceWorker();
  const result = await worker.send(
    { type: 'ZEROPHISH_SCAN_URL', content: 'https://example.test/path' },
    { id: 'test-extension' },
  );
  assert.equal(result.ok, true);
  assert.deepEqual(
    JSON.parse(worker.requests[0].options.body),
    { content: 'https://example.test/path', scan_type: 'URL' },
  );
});

test('scan errors surface the backend message without storing email content', async () => {
  const worker = loadServiceWorker({
    fetchResponse: async () => ({
      ok: false,
      status: 503,
      async json() {
        return { detail: 'Scanner is unavailable.' };
      },
    }),
  });
  const result = await worker.send(
    { type: 'ZEROPHISH_SCAN_EMAIL', content: 'private message text' },
    { tab: { url: 'https://outlook.office.com/mail/inbox' } },
  );
  assert.equal(result.ok, false);
  assert.equal(result.error, 'Scanner is unavailable.');
  assert.equal(worker.requests.length, 1);
});

test('Gmail button appears without scanning; clicking sends current content and renders the real assessment', async () => {
  const app = loadContentScript();
  const button = app.document.getElementById('zerophish-scan-email-button');
  assert.ok(button);
  assert.equal(app.sentMessages.length, 0);

  const pendingScan = button.click();
  const loadingPanel = app.document.getElementById('zerophish-scan-email-panel');
  assert.equal(loadingPanel.querySelector('[data-role="spinner"]').style.display, 'inline-block');
  assert.equal(button.disabled, true);
  await pendingScan;
  assert.equal(app.sentMessages.length, 1);
  assert.equal(app.sentMessages[0].type, 'ZEROPHISH_SCAN_EMAIL');
  assert.match(app.sentMessages[0].content, /From: alerts@example\.test/);
  assert.match(app.sentMessages[0].content, /Subject: Verify your account/);
  assert.match(app.sentMessages[0].content, /Open this link to restore access\./);
  assert.match(
    app.sentMessages[0].content,
    /Link destinations:\n- Restore access: https:\/\/lookalike\.example\/login/,
  );

  const panel = app.document.getElementById('zerophish-scan-email-panel');
  assert.equal(panel.querySelector('[data-role="spinner"]').style.display, 'none');
  assert.equal(panel.querySelector('[data-role="title"]').textContent, 'Phishing — ZeroPhish AI assessment');
  assert.equal(panel.querySelector('[data-role="score"]').textContent, 'Risk score: 83/100');
  assert.equal(
    panel.querySelector('[data-role="details"]').textContent,
    'Urgent credential request detected.',
  );
});

test('empty email bodies show a local error and are never sent', async () => {
  const app = loadContentScript();
  app.body.innerText = '   ';
  await app.document.getElementById('zerophish-scan-email-button').click();
  assert.equal(app.sentMessages.length, 0);
  const panel = app.document.getElementById('zerophish-scan-email-panel');
  assert.equal(panel.querySelector('[data-role="title"]').textContent, 'Email could not be scanned');
});

test('Outlook receives an explicit Scan Email action for the open message', async () => {
  const app = loadContentScript('outlook.office.com');
  const button = app.document.getElementById('zerophish-scan-email-button');
  assert.ok(button);
  assert.equal(app.sentMessages.length, 0);

  await button.click();

  assert.equal(app.sentMessages.length, 1);
  assert.match(app.sentMessages[0].content, /Subject: Verify your account/);
});

test('Gmail navigation refreshes the button context and does not duplicate it', async () => {
  const app = loadContentScript();
  const button = app.document.getElementById('zerophish-scan-email-button');
  await button.click();
  assert.ok(app.document.getElementById('zerophish-scan-email-panel'));

  app.subject.innerText = 'Different email';
  app.observer()();

  assert.equal(app.document.getElementById('zerophish-scan-email-panel'), null);
  assert.equal(app.document.getElementById('zerophish-scan-email-button'), button);
  assert.equal(app.toolbar.children.filter((child) => child.id === 'zerophish-scan-email-button').length, 1);

  await button.click();
  assert.match(app.sentMessages[1].content, /Subject: Different email/);
});

test('popup links use the configured local API and project source links are current', () => {
  const popupHtml = fs.readFileSync(
    path.join(extensionRoot, 'popup.html'),
    'utf8',
  );
  const popupJs = fs.readFileSync(path.join(extensionRoot, 'popup.js'), 'utf8');
  const manifest = fs.readFileSync(
    path.join(extensionRoot, 'manifest.json'),
    'utf8',
  );
  assert.match(popupJs, /http:\/\/127\.0\.0\.1:8000/);
  assert.match(popupHtml, /http:\/\/127\.0\.0\.1:8000\/dashboard/);
  assert.doesNotMatch(
    `${popupJs}\n${popupHtml}\n${manifest}`,
    /zerophish-ai-uxyb\.onrender\.com/,
  );
  assert.doesNotMatch(`${popupJs}\n${popupHtml}\n${manifest}`, /github\.com\/Sharif4266/);
});
