// Signed-in behaviour on the production build with the content policy on (plan
// 5.3). The API host is answered by ../fake-api.cjs.
const base = require('@playwright/test');
const { fakeApi, multipart, PASSWORD } = require('../fake-api.cjs');
const { ready, semantics } = require('../helpers.cjs');

const { expect } = base;
const test = base.test.extend({
  api: [async ({ context, page }, use) => {
    const api = await fakeApi(context);
    await context.exposeBinding('__violation', (_, what) => api.problems.push(`content policy refused ${what}`));
    await context.addInitScript(() => document.addEventListener(
      'securitypolicyviolation', (e) => window.__violation(`${e.violatedDirective} ${e.blockedURI}`)));
    page.on('pageerror', (error) => api.problems.push(`page error: ${error.message}`));
    await use(api);
    expect(api.problems).toEqual([]);
  }, { auto: true }],
});

// Chromium's own fake microphone: it beeps, and MediaRecorder delivers it.
test.use({
  viewport: { width: 1440, height: 900 },
  isMobile: false,
  hasTouch: false,
  permissions: ['microphone'],
  launchOptions: { args: ['--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream'] },
});

const PAU = 'pau.prova@example.test';
const NURIA = 'nuria.assaig@example.test';
const AINA = 'aina.inventada@example.test';
const BRU = 'bru.fabulat@example.test';
const ADMIN = 'ona.gestora@example.test';
const EXPIRED = 'La sessió ha caducat. Torna a iniciar sessió.';
const SENT = 'Els resultats s’han registrat correctament.';

const app = (page) => page.locator('flt-semantics-host');
const button = (page, name) => app(page).getByRole('button', { name, exact: true });
const link = (page, name) => app(page).getByRole('link', { name, exact: true });
const says = (page, text) => app(page).getByText(text).or(app(page).getByLabel(text)).first();
const hash = (page) => expect.poll(() => new URL(page.url()).hash);

/** Opens an address of the app, as typing it would. */
async function open(page, address) {
  await page.goto(address);
  await ready(page);
  await semantics(page);
}

/** Loads the site anew, as a visitor who comes back does. */
async function comeBack(page, address = '/') {
  await page.goto('about:blank');
  await open(page, address);
}

async function fill(page, name, value) {
  const box = app(page).getByRole('textbox', { name, exact: name === 'Nom' });
  // Flutter puts its own field in place after the click: what is typed before
  // that is lost.
  await expect(async () => {
    await box.click();
    await expect(box).toBeFocused({ timeout: 1000 });
    await page.waitForTimeout(150);
    await box.fill(value);
    await page.waitForTimeout(150);
    await expect(box).toHaveValue(value, { timeout: 1000 });
  }).toPass();
}

async function signIn(page, email) {
  await open(page, '/#/auth');
  await fill(page, 'Email', email);
  await fill(page, 'Contrasenya', PASSWORD);
  await button(page, 'Inicia sessió').last().click();
}

/** Signs in and waits for the home of that account. */
async function signedIn(page, email) {
  await signIn(page, email);
  const home = { [AINA]: '#/doctor', [BRU]: '#/doctor', [NURIA]: '#/activities' }[email] ?? '#/patient';
  await hash(page).toBe(home);
}

/** Through the shell's own control and its question. */
async function signOut(page) {
  await button(page, 'Tanca la sessió').click();
  await expect(says(page, 'Vols tancar la sessió?')).toBeVisible();
  await button(page, 'Tanca la sessió').last().click();
  await expect(button(page, 'EN, switch to English')).toBeVisible();
}

/** Everything a screen reader is told. */
const screenText = (page) => app(page).evaluate((host) => [
  host.innerText,
  ...[...host.querySelectorAll('[aria-label]')].map((e) => e.getAttribute('aria-label')),
].join('\n'));

const json = (entry) => JSON.parse(entry.body.toString());

test('a patient who has not answered today lands on the recorder', async ({ page, api }) => {
  await signedIn(page, PAU);
  await expect(button(page, 'Prem per començar')).toBeVisible();
  await expect(says(page, 'Com ha anat el dia de prova?')).toBeVisible();
  expect(api.calls('GET', /^\/question\/daily$/)).toHaveLength(1);
});

test('a patient who has answered today lands on the activities', async ({ page, api }) => {
  await signedIn(page, NURIA);
  await expect(says(page, 'Activitats')).toBeVisible();
  expect(api.calls('GET', /^\/question\//)).toHaveLength(0);
});

for (const role of ['patient', 'doctor']) {
  test(`registering as a ${role} opens that home`, async ({ page, api }) => {
    const email = `nou.${role}@example.test`;
    await open(page, '/#/auth/register');
    if (role === 'doctor') await app(page).getByText('Soc metge').or(app(page).getByLabel('Soc metge')).first().click();
    await button(page, 'Continua').click();
    await fill(page, 'Nom', 'Nou');
    await fill(page, 'Cognoms', 'Fictici');
    const sex = async () => {
      await app(page).getByRole('button', { name: /Sexe/ }).click();
      await button(page, 'Dona').click();
    };
    if (role === 'doctor') await sex();
    await fill(page, 'Email', email);
    await fill(page, 'Contrasenya', PASSWORD);
    if (role === 'patient') {
      await button(page, 'Continua').click();
      await sex();
      await fill(page, 'Edat', '50');
      await fill(page, 'Alçada (cm)', '170');
      await fill(page, 'Pes (kg)', '65');
      await fill(page, 'Diagnòstic', 'Dada inventada');
      await fill(page, 'Tractament', 'Cap');
    }
    await button(page, 'Crea el compte').click();
    await hash(page).toBe(role === 'doctor' ? '#/doctor' : '#/patient');
    const sent = api.calls('POST', new RegExp(`^/user/${role}$`));
    expect(sent).toHaveLength(1);
    expect(json(sent[0])).toMatchObject({ email, name: 'Nou', surname: 'Fictici', gender: 'female' });
    await expect(role === 'doctor' ? says(page, 'Encara no tens pacients assignats')
      : button(page, 'Prem per començar')).toBeVisible();
  });
}

/** Seconds of sound and loudest sample of a 16 bit WAV file. */
function wav(bytes) {
  expect(bytes.subarray(0, 4).toString()).toBe('RIFF');
  const data = bytes.readUInt32LE(40);
  let peak = 0;
  for (let i = 44; i + 1 < 44 + data; i += 2) peak = Math.max(peak, Math.abs(bytes.readInt16LE(i)));
  return { seconds: data / bytes.readUInt32LE(28), peak };
}

test('a recording sends every piece in order, the completion last, and loses no sound', async ({ page, api }) => {
  await signedIn(page, PAU);
  await button(page, 'Prem per començar').click();
  await expect(button(page, 'Atura i envia')).toBeVisible();
  const started = Date.now();
  // Two full pieces of 6 s and a short last one.
  await page.waitForTimeout(14000);
  const recorded = (Date.now() - started) / 1000;
  await button(page, 'Atura i envia').click();
  await expect(says(page, 'Resposta enregistrada!')).toBeVisible();
  await expect(says(page, 'Transcripció inventada de prova.')).toBeVisible();

  const calls = api.log.filter((entry) => entry.path.startsWith('/transcription/'));
  expect(calls.map((entry) => entry.path)).toEqual([
    '/transcription/chunk', '/transcription/chunk', '/transcription/chunk', '/transcription/complete',
  ]);
  const pieces = calls.slice(0, -1).map((entry) => multipart(entry.body, entry.type));
  expect(pieces.map((piece) => piece.chunk_index)).toEqual(['0', '1', '2']);
  const session = pieces[0].session_id;
  expect(pieces.map((piece) => piece.session_id)).toEqual([session, session, session]);
  expect(json(calls.at(-1))).toEqual({
    session_id: session, question_id: '22222222-2222-4222-8222-222222222222',
  });
  const sound = pieces.map((piece) => wav(piece.audio_blob));
  const total = sound.reduce((sum, piece) => sum + piece.seconds, 0);
  console.log(`recorded ${recorded.toFixed(2)} s, sent ${sound.map((p) => p.seconds.toFixed(2)).join(' + ')} = ${total.toFixed(2)} s`);
  expect(Math.abs(total - recorded)).toBeLessThan(1);
  for (const piece of sound) expect(piece.peak).toBeGreaterThan(0);
});

test('a refused microphone is said and nothing is sent', async ({ context, page, api }) => {
  await context.addInitScript(() => {
    navigator.mediaDevices.getUserMedia = () =>
      Promise.reject(new DOMException('Permission denied', 'NotAllowedError'));
  });
  await signedIn(page, PAU);
  await button(page, 'Prem per començar').click();
  await expect(says(page, 'No podem sentir-te')).toBeVisible();
  await expect(button(page, 'Torna a demanar el micròfon')).toBeVisible();
  expect(api.log.filter((entry) => entry.path.startsWith('/transcription/'))).toHaveLength(0);
});

async function playMemory(page) {
  const card = (i) => app(page).getByRole('button', { name: new RegExp(`^Carta ${i}, `) });
  const name = (i) => card(i).evaluate((e) => (e.getAttribute('aria-label') || e.textContent).replace(/^Carta \d+, /, ''));
  const places = new Map();
  await expect(card(30)).toBeVisible();
  for (let i = 1; i <= 30; i += 2) {
    for (const n of [i, i + 1]) {
      await card(n).click();
      await expect.poll(() => name(n)).not.toBe('tapada');
      const face = (await name(n)).replace(', parella trobada', '');
      places.set(face, [...(places.get(face) ?? []), n]);
    }
    // A wrong pair turns back by itself.
    await expect.poll(async () => `${await name(i)}|${await name(i + 1)}`)
      .toMatch(/^tapada\|tapada$|parella trobada\|.*parella trobada$/);
  }
  expect(places.size).toBe(15);
  for (const [first, second] of places.values()) {
    if ((await name(first)) !== 'tapada') continue;
    await card(first).click();
    await card(second).click();
    await expect.poll(() => name(second)).toContain('parella trobada');
  }
}

const SUDOKU = '694175823357248169812369754135627948946813275728594631269451387581736492473982516';

async function playSudoku(page) {
  await expect(button(page, 'Comprova')).toBeVisible();
  // The arrows stop at the first cell; a digit on a given changes nothing.
  for (let i = 0; i < 81; i++) await page.keyboard.press('ArrowLeft');
  for (const digit of SUDOKU) {
    await page.keyboard.press(digit);
    await page.keyboard.press('ArrowRight');
  }
  await button(page, 'Comprova').click();
}

// Right or wrong, six rows end the game.
async function playWordle(page) {
  await button(page, 'Comença').click();
  await expect(button(page, 'Comença')).toHaveCount(0);
  const result = button(page, 'Accepta');
  for (let guess = 0; guess < 6; guess++) {
    for (const letter of 'PORTA') await page.keyboard.press(`Key${letter}`);
    await page.keyboard.press('Enter');
    await page.waitForTimeout(300);
    if (await result.count()) break;
  }
}

async function playSorting(page) {
  await button(page, 'Comença').click();
  const target = button(page, 'Triangle, vermell, 1 símbol');
  for (let card = 0; card < 18; card++) await target.click();
}

async function playStroop(page) {
  await button(page, 'Comença').click();
  for (let item = 0; item < 20; item++) await button(page, 'Vermell').click();
}

const GAMES = [
  { name: 'Memory Animals', path: '/activities/memory-animals', play: playMemory, send: 'Envia els resultats', title: 'Memory Animals' },
  { name: 'Memory Monuments', path: '/activities/memory-monuments', play: playMemory, send: 'Envia els resultats', title: 'Memory Monuments' },
  { name: 'Sudoku', path: '/activities/sudoku?level=easy', play: playSudoku, send: 'Accepta', title: 'Sudoku (fàcil)' },
  { name: 'Wordle', path: '/activities/wordle?level=easy', play: playWordle, send: 'Accepta', title: 'Wordle Fàcil' },
  { name: 'Sorting', path: '/activities/sorting?level=guided', play: playSorting, close: 'Tanca', after: '#/activities', note: 'Resultats enviats automàticament.' },
  { name: 'Stroop', path: '/tests/stroop', play: playStroop, close: 'Torna als tests', after: '#/tests' },
];

const completions = (api) => api.calls('POST', /^\/activity\/complete$/);

for (const game of GAMES) {
  test(`${game.name} sends its result once`, async ({ page, api }) => {
    await signedIn(page, NURIA);
    await open(page, `/#${game.path}`);
    await game.play(page);
    if (game.send) {
      const send = button(page, game.send);
      await expect(send).toBeVisible();
      expect(completions(api)).toHaveLength(0);
      let release;
      api.holds.push({ method: 'POST', path: /complete$/, until: new Promise((done) => { release = done; }) });
      await send.click();
      await expect.poll(() => completions(api).length).toBe(1);
      // A second press while it is on its way.
      await send.click({ force: true, timeout: 2000 }).catch(() => {});
      release();
      await expect(says(page, SENT)).toBeVisible();
      await hash(page).toBe('#/activities');
    } else {
      await expect(button(page, game.close)).toBeVisible();
      await expect.poll(() => completions(api).length).toBe(1);
      if (game.note) await expect(says(page, game.note)).toBeVisible();
      await button(page, game.close).click();
      await hash(page).toBe(game.after);
    }
    await page.waitForTimeout(1000);
    expect(completions(api)).toHaveLength(1);
    const sent = json(completions(api)[0]);
    expect(Object.keys(sent).sort()).toEqual(['id', 'score', 'seconds_to_finish']);
    expect(sent.score).toBeGreaterThanOrEqual(0);
    expect(sent.score).toBeLessThanOrEqual(10);
    if (game.title) {
      const asked = api.calls('GET', /^\/activity$/).map((entry) => entry.query.get('title'));
      expect(asked).toContain(game.title);
    }
  });
}

test('a result that fails can be sent again, with the same values', async ({ page, api }) => {
  api.faults.push({ method: 'POST', path: /complete$/, times: 1, status: 500 });
  await signedIn(page, NURIA);
  await open(page, '/#/tests/stroop');
  await playStroop(page);
  await expect(says(page, 'No s’han pogut enviar els resultats.')).toBeVisible();
  await button(page, 'Torna-ho a provar').click();
  await expect(says(page, 'No s’han pogut enviar els resultats.')).toHaveCount(0);
  await expect.poll(() => completions(api).length).toBe(2);
  expect(json(completions(api)[1])).toEqual(json(completions(api)[0]));
});

test('the QR code for the report is asked for once and shown', async ({ page, api }) => {
  await signedIn(page, NURIA);
  await open(page, '/#/qr');
  await button(page, 'Genera el QR').click();
  await expect(says(page, 'Codi QR per a l’informe mèdic')).toBeVisible();
  await expect(says(page, 'El codi caduca al cap de 10 minuts.')).toBeVisible();
  const asked = api.calls('POST', /^\/qr$/);
  expect(asked).toHaveLength(1);
  expect(json(asked[0])).toMatchObject({ format: 'png' });
  expect(json(asked[0])).not.toHaveProperty('patient_email');
});

const NAMES = ['Berta Sintètica', 'Cesc Simulat'];

for (const [backend, oldList, records] of [['new', false, 0], ['old', true, 2]]) {
  test(`the doctor's list with the ${backend} backend's answer`, async ({ page, api }) => {
    api.oldList = oldList;
    await signedIn(page, AINA);
    for (const name of NAMES) await expect(link(page, name)).toBeVisible();
    await page.waitForTimeout(1000);
    expect(api.calls('GET', /^\/user\/[^/]+@/)).toHaveLength(records);
    await expect(says(page, 'No s’han pogut carregar les dades d’aquest pacient.')).toHaveCount(0);
    await expect.poll(async () => (await screenText(page)).match(/Puntuació global: \d/g)?.length).toBe(2);
  });
}

test('a doctor adds a patient and unlinks one', async ({ page, api }) => {
  await signedIn(page, AINA);
  await expect(link(page, NAMES[0])).toBeVisible();
  await fill(page, 'Cerca pacients per nom o cognom', 'Elna');
  await button(page, 'Afegeix Elna Provatura').click();
  await expect(says(page, 'Pacient afegit a la teva llista.')).toBeVisible();
  await expect(link(page, 'Elna Provatura')).toBeVisible();
  await button(page, 'Desvincula Cesc Simulat').click();
  await expect(says(page, 'Pacient eliminat de la teva llista.')).toBeVisible();
  await expect(link(page, 'Cesc Simulat')).toHaveCount(0);
  expect(json(api.calls('POST', /assign$/)[0])).toEqual({ patients: ['elna.provatura@example.test'] });
  expect(json(api.calls('POST', /unassign$/)[0])).toEqual({ patients: ['cesc.simulat@example.test'] });
});

/** Nothing of Aina's patients is on the screen. */
async function nothingOfAina(page) {
  const text = await screenText(page);
  for (const trace of ['Berta', 'Sintètica', 'berta.', 'Cesc', 'Simulat', 'cesc.', 'Aina']) {
    expect(text).not.toContain(trace);
  }
}

test('the next doctor sees nothing of the one before', async ({ page, api }) => {
  await signedIn(page, AINA);
  await link(page, NAMES[0]).click();
  await expect(button(page, 'Codi QR')).toBeVisible();
  const address = new URL(page.url()).hash;
  await button(page, 'Torna a Els meus pacients').click();
  await hash(page).toBe('#/doctor');
  await signOut(page);
  api.retired.add(AINA);

  // No reload: whatever the app kept in memory is still there. His own list is
  // slow, so anything left over would be on the screen meanwhile.
  let release;
  api.holds.push({ method: 'GET', path: /mine$/, until: new Promise((done) => { release = done; }) });
  await signedIn(page, BRU);
  await expect.poll(() => api.calls('GET', /mine$/).length).toBe(2);
  await expect(says(page, 'Els meus pacients')).toBeVisible();
  await page.waitForTimeout(1000);
  await nothingOfAina(page);
  api.holds.length = 0;
  release();
  await expect(link(page, 'Dídac Imaginari')).toBeVisible();
  await nothingOfAina(page);
  const before = api.log.length;
  await open(page, `/${address}`);
  await expect(says(page, 'No s’ha pogut carregar el pacient')).toBeVisible();
  await nothingOfAina(page);
  expect(api.log.slice(before).filter((entry) => entry.path.includes('berta'))).toHaveLength(0);
});

test('a list that arrives after its doctor has left is dropped', async ({ page, api }) => {
  let release;
  api.holds.push({ method: 'GET', path: /mine$/, until: new Promise((done) => { release = done; }) });
  await signedIn(page, AINA);
  await expect.poll(() => api.calls('GET', /mine$/).length).toBe(1);
  api.holds.length = 0;
  await signOut(page);
  await signedIn(page, BRU);
  await expect(link(page, 'Dídac Imaginari')).toBeVisible();
  release();
  await page.waitForTimeout(2000);
  await expect(link(page, 'Dídac Imaginari')).toBeVisible();
  for (const name of NAMES) await expect(link(page, name)).toHaveCount(0);
});

for (const [who, screen] of [[NURIA, '#/qr'], [AINA, '#/doctor']]) {
  test(`a 401 in the middle leads to sign-in with the message (${screen})`, async ({ page, api }) => {
    await signedIn(page, who);
    if (who === AINA) {
      await expect(link(page, NAMES[0])).toBeVisible();
      api.expired = true;
      await link(page, NAMES[0]).click();
    } else {
      await open(page, '/#/qr');
      await expect(button(page, 'Genera el QR')).toBeVisible();
      api.expired = true;
      await button(page, 'Genera el QR').click();
    }
    await hash(page).toBe('#/auth');
    await expect(says(page, EXPIRED)).toBeVisible();
    // The session is gone from the browser too.
    const sent = api.log.length;
    await comeBack(page, `/${screen}`);
    await hash(page).toBe('#/auth');
    expect(api.log).toHaveLength(sent);
  });
}

for (const [role, email, home] of [
  ['patient', PAU, '#/patient'],
  ['doctor', AINA, '#/doctor'],
  ['admin', ADMIN, '#/patient'],
]) {
  test(`a stored ${role} session opens its home from the start address`, async ({ page, api }) => {
    await signedIn(page, email);
    await comeBack(page);
    await hash(page).toBe(home);
    await expect(role === 'doctor' ? link(page, NAMES[0]) : button(page, 'Prem per començar')).toBeVisible();
    expect(api.calls('GET', /^\/user\/login$/)).toHaveLength(1);
  });
}

test('a reload keeps the session', async ({ page, api }) => {
  await signedIn(page, NURIA);
  await open(page, '/#/qr');
  await page.reload();
  await ready(page);
  await hash(page).toBe('#/qr');
  await expect(button(page, 'Genera el QR')).toBeVisible();
  expect(api.calls('GET', /^\/user\/login$/)).toHaveLength(1);
});

for (const [email, demo, home] of [
  [NURIA, 'Demo pacient', '#/activities'],
  [AINA, 'Demo doctor', '#/doctor'],
  [AINA, 'Demo pacient', '#/doctor'],
]) {
  test(`${demo} in between does not end the session of ${email}`, async ({ page, api }) => {
    await signedIn(page, email);
    await page.waitForTimeout(1000);
    await open(page, '/#/auth');
    const sent = api.log.length;
    await button(page, demo).click();
    await expect(button(page, 'Surt de la demo')).toBeVisible();
    await page.reload();
    await ready(page);
    await expect(button(page, 'Surt de la demo')).toBeVisible();
    await page.waitForTimeout(2000);
    expect(api.log).toHaveLength(sent);
    await button(page, 'Surt de la demo').click();
    const dialog = says(page, 'Vols tancar la sessió?');
    await expect(dialog.or(button(page, 'EN, switch to English'))).toBeVisible();
    if (await dialog.count()) await button(page, 'Tanca la sessió').last().click();
    await expect(button(page, 'Surt de la demo')).toHaveCount(0);
    await comeBack(page);
    await hash(page).toBe(home);
    await expect(email === AINA ? link(page, NAMES[0]) : says(page, 'Activitats')).toBeVisible();
  });
}

// What an error text must never hold: an address, an email, an exception.
const LEAK = /https?:|apibits|\/api\/|[\w.]+@[\w.]+|Exception|XMLHttpRequest|TypeError|<html|planted/i;
const FAILURES = {
  'no network': { abort: true },
  'a server error in JSON': {
    status: 500,
    body: '{"message":"planted Exception at http://intern.example.test/tracia for algu@example.test"}',
  },
  'a server error page': {
    status: 500,
    body: '<html>planted Exception at http://intern.example.test/tracia for algu@example.test</html>',
  },
  'a gateway error page': {
    status: 502,
    body: '<html>planted Exception at http://intern.example.test/tracia for algu@example.test</html>',
  },
};

const registerDoctor = async (page) => {
  await open(page, '/#/auth/register');
  await app(page).getByText('Soc metge').or(app(page).getByLabel('Soc metge')).first().click();
  await button(page, 'Continua').click();
  await fill(page, 'Nom', 'Nou');
  await fill(page, 'Cognoms', 'Fictici');
  await app(page).getByRole('button', { name: /Sexe/ }).click();
  await button(page, 'Dona').click();
  await fill(page, 'Email', 'nou.metge@example.test');
  await fill(page, 'Contrasenya', PASSWORD);
  await button(page, 'Crea el compte').click();
};
const registerPatient = async (page) => {
  await open(page, '/#/auth/register');
  await button(page, 'Continua').click();
  await fill(page, 'Nom', 'Nou');
  await fill(page, 'Cognoms', 'Fictici');
  await fill(page, 'Email', 'nou.pacient@example.test');
  await fill(page, 'Contrasenya', PASSWORD);
  await button(page, 'Continua').click();
  await app(page).getByRole('button', { name: /Sexe/ }).click();
  await button(page, 'Dona').click();
  await fill(page, 'Edat', '50');
  await fill(page, 'Alçada (cm)', '170');
  await fill(page, 'Pes (kg)', '65');
  await fill(page, 'Diagnòstic', 'Dada inventada');
  await fill(page, 'Tractament', 'Cap');
  await button(page, 'Crea el compte').click();
};
const onList = async (page) => {
  await signedIn(page, AINA);
  await expect(link(page, NAMES[0])).toBeVisible();
};

// [what fails, the request, how the screen gets there]
const SCREENS = [
  ['signing in', 'POST', /^\/user\/login$/, (page) => signIn(page, PAU)],
  ['the profile after signing in', 'GET', /^\/user$/, (page) => signIn(page, PAU)],
  ['registering a patient', 'POST', /^\/user\/patient$/, registerPatient],
  ['registering a doctor', 'POST', /^\/user\/doctor$/, registerDoctor],
  ['the daily question', 'GET', /^\/question\/daily$/, (page) => signedIn(page, PAU)],
  ['the diary question', 'GET', /^\/question\/diary$/, async (page) => {
    await signedIn(page, NURIA);
    await open(page, '/#/diary');
  }],
  ['the recommended activity', 'GET', /recommended$/, async (page) => {
    await signedIn(page, NURIA);
    await open(page, '/#/recommended');
  }],
  ["the Supera't card", 'GET', /llm-recommendation$/, async (page) => {
    await signedIn(page, NURIA);
    await open(page, '/#/superat');
  }],
  ['sending a result', 'POST', /complete$/, async (page) => {
    await signedIn(page, NURIA);
    await open(page, '/#/tests/stroop');
    await playStroop(page);
  }],
  ['sending a recording', 'POST', /chunk$/, async (page) => {
    await signedIn(page, PAU);
    await button(page, 'Prem per començar').click();
    await page.waitForTimeout(11000);
    await button(page, 'Atura i envia').click();
  }],
  ['the QR code', 'POST', /^\/qr$/, async (page) => {
    await signedIn(page, NURIA);
    await open(page, '/#/qr');
    await button(page, 'Genera el QR').click();
  }],
  ["the doctor's list", 'GET', /mine$/, (page) => signedIn(page, AINA)],
  ['the search', 'GET', /search$/, async (page) => {
    await onList(page);
    await fill(page, 'Cerca pacients per nom o cognom', 'Elna');
  }],
  ['adding a patient', 'POST', /assign$/, async (page) => {
    await onList(page);
    await fill(page, 'Cerca pacients per nom o cognom', 'Elna');
    await button(page, 'Afegeix Elna Provatura').click();
  }],
  ['unlinking a patient', 'POST', /unassign$/, async (page) => {
    await onList(page);
    await button(page, 'Desvincula Cesc Simulat').click();
  }],
  ["a patient's page", 'GET', /^\/user\/berta/, async (page) => {
    await onList(page);
    await link(page, NAMES[0]).click();
  }],
  ['the report', 'GET', /^\/report\//, async (page) => {
    await onList(page);
    await link(page, NAMES[0]).click();
    await button(page, 'Descarrega l’informe').click();
  }],
];

for (const [what, method, path, reach] of SCREENS) {
  for (const [how, failure] of Object.entries(FAILURES)) {
    test(`${what} with ${how}: the message names no address, email or exception`, async ({ page, api }) => {
      api.faults.push({ method, path, ...failure });
      await reach(page);
      await expect.poll(() => api.calls(method, path).length).toBeGreaterThan(0);
      await expect(says(page, /No (s|hem )|Error|error/)).toBeVisible();
      // The patient page shows the patient's email on a line of its own: that is
      // data, not a message.
      expect((await screenText(page)).replace(/^\S+@example\.test$/gm, '')).not.toMatch(LEAK);
    });
  }
}

for (const [email, home] of [[PAU, '#/patient'], [AINA, '#/doctor']]) {
  test(`a sign-in without its profile keeps no session (${home})`, async ({ page, api }) => {
    api.faults.push({ method: 'GET', path: /^\/user$/, times: 1, abort: true });
    await signIn(page, email);
    await expect(says(page, /No s/)).toBeVisible();
    await comeBack(page);
    await page.waitForTimeout(2000);
    expect(['', '#/']).toContain(new URL(page.url()).hash);
    for (const other of ['#/patient', '#/doctor']) {
      await comeBack(page, `/${other}`);
      await hash(page).toBe('#/auth');
    }
  });

  test(`a page closed during sign-in starts in its own home (${home})`, async ({ context, page, api }) => {
    // Never released: the page is gone before the answer.
    api.holds.push({ method: 'GET', path: /^\/user$/, until: new Promise(() => {}) });
    await signIn(page, email);
    await expect.poll(() => api.calls('GET', /^\/user$/).length).toBe(1);
    api.holds.length = 0;
    // Closed, not left: no handler of the old page runs any more.
    await page.close();
    const next = await context.newPage();
    await open(next, '/');
    await hash(next).toBe(home);
    await expect(home === '#/doctor' ? link(next, NAMES[0]) : button(next, 'Prem per començar')).toBeVisible();
  });
}

// Last: the report's download changed most recently.
test('the report is downloaded as a PDF', async ({ page, api }) => {
  await signedIn(page, AINA);
  await link(page, NAMES[0]).click();
  const download = page.waitForEvent('download');
  await button(page, 'Descarrega l’informe').click();
  const file = await download;
  expect(file.suggestedFilename()).toBe('informe_Berta_Sintètica.pdf');
  const chunks = [];
  for await (const chunk of await file.createReadStream()) chunks.push(chunk);
  expect(Buffer.concat(chunks).equals(api.pdf)).toBe(true);
  await expect(says(page, 'L’informe s’ha descarregat.')).toBeVisible();
  expect(api.calls('GET', /^\/report\//)).toHaveLength(1);
});
