// Runs on every request to a dev site. Terraform fills in SITE_NAME.
import cf from 'cloudfront';
import crypto from 'crypto';

const SITE_NAME = '${site_name}';
const COOKIE_NAME = 'dev_access';
const LOGIN_SECONDS = 7 * 24 * 60 * 60;

const passwords = cf.kvs();

async function handler(event) {
  const request = event.request;
  const passwordHash = await passwords.get(SITE_NAME);

  if (request.uri === '/__lock/login') {
    return login(request, passwordHash);
  }

  if (request.uri.startsWith('/__lock/')) {
    request.uri = '/dev-lock-page/index.html';
    return request;
  }

  const cookie = request.cookies[COOKIE_NAME];
  if (!cookie || !isValidLogin(cookie.value, passwordHash)) {
    return redirectToLockPage(request);
  }

  // Same rule as the spa_rewrite function that prod uses
  if (!request.uri.split('/').pop().includes('.')) {
    request.uri = '/index.html';
  }
  return request;
}

// The password comes in a header, because CloudFront functions can't read a request body
function login(request, passwordHash) {
  const header = request.headers['x-dev-password'];
  const attempt = header ? header.value : '';

  if (crypto.createHash('sha256').update(attempt).digest('hex') !== passwordHash) {
    return {
      statusCode: 401,
      statusDescription: 'Unauthorized',
      headers: { 'cache-control': { value: 'no-store' } },
    };
  }

  const expires = String(Math.floor(Date.now() / 1000) + LOGIN_SECONDS);
  const cookies = {};
  cookies[COOKIE_NAME] = {
    value: expires + '.' + sign(expires, passwordHash),
    attributes: 'Path=/; Max-Age=' + LOGIN_SECONDS + '; Secure; HttpOnly; SameSite=Lax',
  };

  return {
    statusCode: 204,
    statusDescription: 'No Content',
    headers: { 'cache-control': { value: 'no-store' } },
    cookies: cookies,
  };
}

function isValidLogin(value, passwordHash) {
  const parts = value.split('.');
  return (
    parts.length === 2 &&
    parts[1] === sign(parts[0], passwordHash) &&
    Number(parts[0]) > Date.now() / 1000
  );
}

// Signing with the password's hash means a new password logs everyone out
function sign(expires, passwordHash) {
  return crypto.createHmac('sha256', passwordHash).update(SITE_NAME + '.' + expires).digest('hex');
}

function redirectToLockPage(request) {
  const query = Object.keys(request.querystring)
    .map((name) => name + '=' + request.querystring[name].value)
    .join('&');
  const next = request.uri + (query ? '?' + query : '');

  return {
    statusCode: 302,
    statusDescription: 'Found',
    headers: {
      location: { value: '/__lock/?next=' + encodeURIComponent(next) },
      'cache-control': { value: 'no-store' },
    },
  };
}
