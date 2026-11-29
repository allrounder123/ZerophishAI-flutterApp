'use strict';

const API_BASE = 'http://127.0.0.1:8000';
const ALLOWED_EMAIL_HOSTS = new Set([
  'mail.google.com',
  'outlook.live.com',
  'outlook.office.com',
]);

async function scanContent(content, scanType) {
  if (typeof content !== 'string' || !content.trim()) {
    throw new Error(
      scanType === 'Email'
        ? 'The opened email has no readable content.'
        : 'Enter a URL to scan.',
    );
  }

  const stored = await chrome.storage.local.get('zp_token');
  const headers = { 'Content-Type': 'application/json' };
  if (typeof stored.zp_token === 'string' && stored.zp_token) {
    headers.Authorization = `Bearer ${stored.zp_token}`;
  }

  let response;
  try {
    response = await fetch(`${API_BASE}/api/scan`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ content: content.trim(), scan_type: scanType }),
      signal: AbortSignal.timeout(60000),
    });
  } catch {
    throw new Error(
      'Cannot reach the ZeroPhish AI backend at 127.0.0.1:8000. Start the FastAPI backend and try again.',
    );
  }

  let data;
  try {
    data = await response.json();
  } catch {
    throw new Error('The ZeroPhish AI backend returned an invalid response.');
  }
  if (!response.ok) {
    const message =
      typeof data?.detail === 'string'
        ? data.detail
        : `The scan request failed (HTTP ${response.status}).`;
    throw new Error(message);
  }
  if (
    !data ||
    typeof data.result !== 'string' ||
    typeof data.risk_score !== 'number' ||
    typeof data.details !== 'string'
  ) {
    throw new Error('The backend did not return a complete scan assessment.');
  }
  return data;
}

chrome.runtime.onMessage.addListener((message, sender, sendResponse) => {
  if (message?.type !== 'ZEROPHISH_SCAN_EMAIL' &&
      message?.type !== 'ZEROPHISH_SCAN_URL') {
    return false;
  }

  const scanType =
    message.type === 'ZEROPHISH_SCAN_EMAIL' ? 'Email' : 'URL';
  if (scanType === 'Email') {
    let senderUrl;
    try {
      senderUrl = new URL(sender.tab?.url || sender.url);
    } catch {
      senderUrl = null;
    }
    if (!senderUrl || !ALLOWED_EMAIL_HOSTS.has(senderUrl.hostname)) {
      sendResponse({
        ok: false,
        error: 'Email scanning can only be started from Gmail or Outlook.',
      });
      return false;
    }
  } else if (sender.id !== chrome.runtime.id) {
    return false;
  }

  scanContent(message.content, scanType)
    .then((data) => sendResponse({ ok: true, data }))
    .catch((error) =>
      sendResponse({
        ok: false,
        error: error instanceof Error ? error.message : 'The scan failed.',
      }),
    );
  return true;
});
