(() => {
  'use strict';

  const BUTTON_ID = 'zerophish-scan-email-button';
  const PANEL_ID = 'zerophish-scan-email-panel';
  const host = window.location.hostname;
  const isGmail = host === 'mail.google.com';
  const isOutlook =
    host === 'outlook.live.com' || host === 'outlook.office.com';
  if (!isGmail && !isOutlook) return;

  let activeKey = '';
  let scanSequence = 0;
  let isScanning = false;
  let updateScheduled = false;
  const elementIds = new WeakMap();
  let nextElementId = 1;

  function isVisible(element) {
    return Boolean(
      element &&
        element.isConnected &&
        element.getAttribute('aria-hidden') !== 'true' &&
        element.getClientRects().length > 0,
    );
  }

  function firstVisible(root, selectors) {
    for (const selector of selectors) {
      const element = root.querySelector(selector);
      if (isVisible(element)) return element;
    }
    return null;
  }

  function gmailEmailView() {
    const main = document.querySelector('[role="main"]') || document;
    const subject = firstVisible(main, ['h2.hP', 'h2[data-thread-perm-id]']);
    const messages = Array.from(
      main.querySelectorAll('.adn, [data-message-id]'),
    ).filter(isVisible);
    const message = messages[messages.length - 1];
    if (!subject || !message) return null;

    const body = firstVisible(message, ['.a3s.aiL', '.a3s', '[role="listitem"]']);
    if (!body) return null;

    const senderNode = firstVisible(message, [
      '.gD[email]',
      '[email][name]',
      '[email]',
    ]);
    const sender =
      senderNode?.getAttribute('email') ||
      senderNode?.getAttribute('name') ||
      senderNode?.getAttribute('aria-label') ||
      '';
    const toolbar = firstVisible(main, [
      '[gh="mtb"]',
      '[role="toolbar"]',
    ]);

    return {
      container: message,
      subject,
      sender,
      body,
      toolbar,
      identity: message.getAttribute('data-message-id') || '',
    };
  }

  function outlookEmailView() {
    const main = document.querySelector('[role="main"]') || document;
    const body = firstVisible(main, [
      '[aria-label="Message body"]',
      '[data-testid="message-body"]',
      '.allowTextSelection',
      '[role="document"]',
    ]);
    if (!body) return null;

    const container =
      body.closest('[data-app-section="MailReadCompose"]') ||
      body.closest('.ReadingPaneContainer') ||
      body.parentElement;
    if (!container) return null;

    const subject = firstVisible(container, [
      'h1[title]',
      'h2[title]',
      '[data-testid="message-subject"]',
      'h1',
      'h2',
    ]);
    if (!subject) return null;

    const senderNode = firstVisible(container, [
      '[email]',
      '[data-testid="sender-name"]',
      '[aria-label*="From"]',
    ]);
    const toolbar = firstVisible(container, [
      '[role="toolbar"]',
      '[data-testid="message-toolbar"]',
    ]);

    return {
      container,
      subject,
      sender:
        senderNode?.getAttribute('email') ||
        senderNode?.getAttribute('aria-label') ||
        senderNode?.innerText ||
        '',
      body,
      toolbar,
      identity: '',
    };
  }

  function currentEmailView() {
    return isGmail ? gmailEmailView() : outlookEmailView();
  }

  function viewKey(view) {
    let id = elementIds.get(view.container);
    if (!id) {
      id = nextElementId++;
      elementIds.set(view.container, id);
    }
    return [
      window.location.hash,
      view.identity,
      view.subject.innerText.trim(),
      view.sender,
      id,
    ].join('|');
  }

  function createPanel() {
    const panel = document.createElement('section');
    panel.id = PANEL_ID;
    panel.setAttribute('role', 'status');
    panel.setAttribute('aria-live', 'polite');
    panel.style.cssText = [
      'position:fixed',
      'right:20px',
      'bottom:20px',
      'z-index:2147483647',
      'width:min(380px,calc(100vw - 32px))',
      'max-height:45vh',
      'overflow:auto',
      'padding:16px',
      'border:1px solid #334155',
      'border-radius:12px',
      'background:#0f172a',
      'color:#e2e8f0',
      'box-shadow:0 12px 40px rgba(0,0,0,.35)',
      'font:14px/1.5 system-ui,-apple-system,Segoe UI,sans-serif',
    ].join(';');

    const title = document.createElement('div');
    title.dataset.role = 'title';
    title.style.cssText = 'font-weight:700;font-size:16px;margin-bottom:8px';
    const spinner = document.createElement('span');
    spinner.dataset.role = 'spinner';
    spinner.setAttribute('aria-hidden', 'true');
    spinner.style.cssText =
      'display:none;width:14px;height:14px;margin-right:8px;vertical-align:-2px;border:2px solid #475569;border-top-color:#60a5fa;border-radius:50%';
    if (typeof spinner.animate === 'function') {
      spinner.animate(
        [{ transform: 'rotate(0deg)' }, { transform: 'rotate(360deg)' }],
        { duration: 900, iterations: Infinity },
      );
    }
    const score = document.createElement('div');
    score.dataset.role = 'score';
    score.style.cssText = 'font-weight:600;margin-bottom:8px';
    const details = document.createElement('div');
    details.dataset.role = 'details';
    details.style.cssText = 'color:#cbd5e1;white-space:pre-wrap';
    const close = document.createElement('button');
    close.type = 'button';
    close.textContent = 'Close';
    close.setAttribute('aria-label', 'Close ZeroPhish scan result');
    close.style.cssText =
      'margin-top:12px;padding:6px 12px;border:1px solid #475569;border-radius:6px;background:#1e293b;color:#e2e8f0;cursor:pointer';
    close.addEventListener('click', () => panel.remove());
    panel.append(spinner, title, score, details, close);
    document.documentElement.appendChild(panel);
    return panel;
  }

  function showPanel(title, details, score = '', color = '#e2e8f0') {
    let panel = document.getElementById(PANEL_ID);
    if (!panel) panel = createPanel();
    panel.querySelector('[data-role="title"]').textContent = title;
    panel.querySelector('[data-role="title"]').style.color = color;
    panel.querySelector('[data-role="spinner"]').style.display =
      title === 'Scanning email…' ? 'inline-block' : 'none';
    panel.querySelector('[data-role="score"]').textContent = score;
    panel.querySelector('[data-role="details"]').textContent = details;
  }

  function readEmail(view) {
    const subject = view.subject.innerText.trim();
    const body = view.body.innerText.trim();
    if (!body) {
      throw new Error(
        'The open email body is empty or unavailable. Try opening the message again.',
      );
    }
    const linkDestinations = Array.from(
      view.body.querySelectorAll('a[href]'),
    )
      .map((anchor) => ({
        label: anchor.innerText.trim(),
        href: anchor.href,
      }))
      .filter(({ href }) => /^https?:\/\//i.test(href))
      .map(({ label, href }) =>
        label ? `- ${label}: ${href}` : `- ${href}`,
      );
    return {
      key: viewKey(view),
      content: [
        view.sender ? `From: ${view.sender}` : '',
        subject ? `Subject: ${subject}` : '',
        'Body:',
        body,
        linkDestinations.length
          ? `Link destinations:\n${[...new Set(linkDestinations)].join('\n')}`
          : '',
      ]
        .filter(Boolean)
        .join('\n'),
    };
  }

  function displayAssessment(data, expectedKey, expectedSequence) {
    if (expectedKey !== activeKey || expectedSequence !== scanSequence) return;
    if (
      !data ||
      typeof data.result !== 'string' ||
      !Number.isFinite(data.risk_score) ||
      data.risk_score < 0 ||
      data.risk_score > 100 ||
      typeof data.details !== 'string'
    ) {
      showPanel(
        'Unexpected scan response',
        'The ZeroPhish AI server returned an incomplete assessment. Please try again.',
        '',
        '#fbbf24',
      );
      return;
    }

    const verdict =
      data.result === 'Safe'
        ? 'Safe'
        : data.result === 'High Risk'
          ? 'Phishing'
          : 'Suspicious';
    const color =
      verdict === 'Safe'
        ? '#34d399'
        : verdict === 'Phishing'
          ? '#f87171'
          : '#fbbf24';
    showPanel(
      `${verdict} — ZeroPhish AI assessment`,
      data.details || 'The server did not provide an explanation.',
      `Risk score: ${data.risk_score}/100`,
      color,
    );
  }

  async function scanOpenEmail() {
    if (isScanning) return;
    const view = currentEmailView();
    if (!view) {
      showPanel(
        'No open email found',
        'Open a message in Gmail or Outlook, then scan it from the message toolbar.',
        '',
        '#fbbf24',
      );
      return;
    }

    let email;
    try {
      email = readEmail(view);
    } catch (error) {
      showPanel('Email could not be scanned', error.message, '', '#fbbf24');
      return;
    }

    isScanning = true;
    const sequence = ++scanSequence;
    const button = document.getElementById(BUTTON_ID);
    if (button) {
      button.disabled = true;
      button.textContent = 'Scanning…';
    }
    showPanel(
      'Scanning email…',
      'Email content is sent to ZeroPhish AI only after you click Scan Email.',
    );
    try {
      const response = await chrome.runtime.sendMessage({
        type: 'ZEROPHISH_SCAN_EMAIL',
        content: email.content,
      });
      if (email.key !== activeKey || sequence !== scanSequence) return;
      if (!response?.ok) {
        throw new Error(response?.error || 'The email scan failed.');
      }
      displayAssessment(response.data, email.key, sequence);
    } catch (error) {
      if (email.key !== activeKey || sequence !== scanSequence) return;
      showPanel(
        'Email scan failed',
        error.message ||
          'Could not reach the ZeroPhish AI backend. Start the backend and try again.',
        '',
        '#f87171',
      );
    } finally {
      if (sequence === scanSequence) {
        isScanning = false;
        const currentButton = document.getElementById(BUTTON_ID);
        if (currentButton) {
          currentButton.disabled = false;
          currentButton.textContent = 'Scan Email';
        }
      }
    }
  }

  function makeButton() {
    const button = document.createElement('button');
    button.id = BUTTON_ID;
    button.type = 'button';
    button.textContent = 'Scan Email';
    button.setAttribute('aria-label', 'Scan the currently open email');
    button.style.cssText = [
      'display:inline-flex',
      'align-items:center',
      'justify-content:center',
      'gap:6px',
      'margin:4px 8px',
      'padding:8px 14px',
      'border:0',
      'border-radius:6px',
      'background:#2563eb',
      'color:white',
      'font:600 13px/1.2 system-ui,-apple-system,Segoe UI,sans-serif',
      'cursor:pointer',
      'position:relative',
      'z-index:10',
    ].join(';');
    button.addEventListener('click', scanOpenEmail);
    return button;
  }

  function updateButton() {
    updateScheduled = false;
    const view = currentEmailView();
    const existing = document.getElementById(BUTTON_ID);
    if (!view) {
      existing?.remove();
      if (activeKey) {
        activeKey = '';
        scanSequence++;
        isScanning = false;
        document.getElementById(PANEL_ID)?.remove();
      }
      return;
    }

    const key = viewKey(view);
    if (activeKey && activeKey !== key) {
      scanSequence++;
      isScanning = false;
      const currentButton = document.getElementById(BUTTON_ID);
      if (currentButton) {
        currentButton.disabled = false;
        currentButton.textContent = 'Scan Email';
      }
      document.getElementById(PANEL_ID)?.remove();
    }
    activeKey = key;
    const button = existing || makeButton();
    const target = view.toolbar || view.container;
    if (button.parentElement === target) return;
    if (target === view.container && target.firstChild) {
      target.insertBefore(button, target.firstChild);
    } else {
      target.appendChild(button);
    }
  }

  function scheduleUpdate() {
    if (updateScheduled) return;
    updateScheduled = true;
    window.requestAnimationFrame(updateButton);
  }

  chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
    if (message?.type !== 'ZEROPHISH_SCAN_CURRENT_EMAIL') return false;
    scanOpenEmail();
    sendResponse({ ok: true });
    return false;
  });

  new MutationObserver(scheduleUpdate).observe(document.documentElement, {
    childList: true,
    subtree: true,
  });
  window.addEventListener('hashchange', scheduleUpdate);
  window.addEventListener('popstate', scheduleUpdate);
  scheduleUpdate();
})();
