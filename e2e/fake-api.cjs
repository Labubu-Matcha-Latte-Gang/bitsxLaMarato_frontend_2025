// A stand-in for https://apibits.kire.ovh. Every request of a signed-in test is
// answered here, so nothing leaves the machine. All people and figures are
// invented. The shapes follow the backend (to_dict, schemas.py) and, for the
// activity summary and the session history (B02, B03), the plan's text and the
// app's models: no sample answer of a real server was available.
const { APP } = require('./helpers.cjs');

const API = 'https://apibits.kire.ovh';
const ORIGIN = new URL(APP).origin;
const PASSWORD = 'Prova1234';

const ago = (days) => new Date(Date.now() - days * 86400000).toISOString();

const patient = (email, name, surname, age) => ({
  email, name, surname,
  role: {
    ailments: 'Dada inventada', treatments: 'Cap, prova sintètica', gender: 'female',
    age, height_cm: 170, weight_kg: 65, doctors: [],
  },
});
const doctor = (email, name, surname, patients) => ({
  email, name, surname, role: { gender: 'female', patients },
});

function users() {
  return [
    patient('pau.prova@example.test', 'Pau', 'Prova', 40),
    patient('nuria.assaig@example.test', 'Núria', 'Assaig', 41),
    patient('berta.sintetica@example.test', 'Berta', 'Sintètica', 42),
    patient('cesc.simulat@example.test', 'Cesc', 'Simulat', 43),
    patient('didac.imaginari@example.test', 'Dídac', 'Imaginari', 44),
    patient('elna.provatura@example.test', 'Elna', 'Provatura', 45),
    doctor('aina.inventada@example.test', 'Aina', 'Inventada',
      ['berta.sintetica@example.test', 'cesc.simulat@example.test']),
    doctor('bru.fabulat@example.test', 'Bru', 'Fabulat', ['didac.imaginari@example.test']),
    // An admin has an empty role (domain/entities/user.py).
    { email: 'ona.gestora@example.test', name: 'Ona', surname: 'Gestora', role: {} },
  ];
}

const ACTIVITY_TITLES = [
  'Memory Animals', 'Memory Monuments', 'Sudoku (fàcil)', 'Sudoku (mitjà)', 'Sudoku (difícil)',
  'Wordle Fàcil', 'Wordle (mitjà)', 'Wordle (difícil)', 'Stroop Test',
];
const activity = (title) => ({
  id: `00000000-0000-4000-8000-${String(ACTIVITY_TITLES.indexOf(title) + 1).padStart(12, '0')}`,
  title, description: 'Activitat inventada.', activity_type: 'concentration', difficulty: 1.5,
});

const scores = () => [40, 33, 26, 19, 12, 5].map((days, i) => ({
  activity_id: activity('Memory Animals').id, activity_title: 'Memory Animals',
  activity_type: 'concentration', completed_at: ago(days), score: 5 + i / 2,
  seconds_to_finish: 90 - i,
}));

const METRICS = { speech_rate: 110, pause_time: 3.5 };

const summary = () => ({
  scores: scores().map(({ activity_id, ...score }) => score),
  sessions: [ago(9), ago(2)],
  last_activity_at: ago(2),
  answers: 1,
});

const record = (user) => ({
  patient: user,
  scores: scores(),
  questions: [{
    question: {
      id: '11111111-1111-4111-8111-111111111111', text: 'Pregunta inventada de prova?',
      question_type: 'speech', difficulty: 1,
    },
    answered_at: ago(2), analysis: METRICS,
  }],
  graph_files: [],
  sessions: [{ created_at: ago(9), metrics: METRICS }, { created_at: ago(2), metrics: METRICS }],
});

// 1x1 white PNG, and the smallest text a PDF reader calls a PDF.
const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/x8AAwMB/6X6gU0AAAAASUVORK5CYII=',
  'base64');
const PDF = Buffer.from('%PDF-1.4\n% informe sintetic de prova\n%%EOF\n');

const b64 = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');

/** The fields and the audio of a multipart/form-data body. */
function multipart(body, contentType) {
  const boundary = Buffer.from(`--${/boundary=(.+)$/.exec(contentType)[1]}`);
  const parts = {};
  let at = body.indexOf(boundary);
  while (at >= 0) {
    const next = body.indexOf(boundary, at + boundary.length);
    if (next < 0) break;
    const part = body.subarray(at + boundary.length + 2, next - 2);
    const split = part.indexOf('\r\n\r\n');
    const head = part.subarray(0, split).toString();
    const name = /name="([^"]+)"/.exec(head)[1];
    const data = part.subarray(split + 4);
    parts[name] = name === 'audio_blob' ? data : data.toString();
    at = next;
  }
  return parts;
}

/**
 * Routes every request of [context]. The app's own origin goes through, the API
 * host is answered from memory, any other host is aborted and noted. Anything
 * the API would not answer (unknown path, no or a foreign token) is noted in
 * `problems`, which every test requires to be empty.
 */
async function fakeApi(context) {
  const byEmail = new Map(users().map((user) => [user.email, user]));
  const tokens = new Map();
  let issued = 0;
  const api = {
    password: PASSWORD,
    pdf: PDF,
    /** Every request answered, in order of arrival. */
    log: [],
    /** What must never happen: unknown paths, outside hosts, wrong tokens. */
    problems: [],
    /** `true` for the backend before B02: no activity in the list. */
    oldList: false,
    /** Emails of patients who have answered today. */
    answeredToday: new Set(['nuria.assaig@example.test']),
    /** `true`: every token is refused from now on. */
    expired: false,
    /** Emails that have signed out: their tokens must not come back. */
    retired: new Set(),
    /** Failures to play: `{method, path, times, abort | status, body}`. */
    faults: [],
    /** Answers to keep back: `{method, path, until}`. */
    holds: [],
    calls(method, path) {
      return api.log.filter((entry) => entry.method === method && path.test(entry.path));
    },
  };

  const token = (email) => {
    const value = `${b64({ alg: 'HS256' })}.${b64({ sub: email, exp: 4102444800, n: ++issued })}.sintetic`;
    tokens.set(value, email);
    return value;
  };
  const session = (email) => ({
    access_token: token(email), already_responded_today: api.answeredToday.has(email),
  });

  function answer(entry) {
    const { method, path, query, user } = entry;
    const json = (body, status = 200) => ({ status, body: JSON.stringify(body), type: 'application/json' });
    const at = `${method} ${path}`;
    const input = () => JSON.parse(entry.body.toString());

    if (at === 'POST /user/login') {
      const { email, password } = input();
      return byEmail.has(email) && password === PASSWORD
        ? json(session(email)) : json({ message: 'Credencials incorrectes.' }, 401);
    }
    if (at === 'POST /user/patient' || at === 'POST /user/doctor') {
      const { password, name, surname, email, ...role } = input();
      const created = {
        email, name, surname,
        role: path === '/user/doctor'
          ? { gender: role.gender, patients: [] }
          : { ailments: null, treatments: null, ...role, doctors: [] },
      };
      byEmail.set(email, created);
      return json({ ...created, access_token: token(email) }, 201);
    }

    if (!user) return null;
    if (api.expired) return json({ message: 'Token caducat.' }, 401);
    const me = byEmail.get(user);
    const isDoctor = Array.isArray(me.role.patients);

    if (at === 'GET /user/login') return json(session(user));
    if (at === 'GET /user') return json(me);

    if (isDoctor) {
      if (at === 'GET /user/doctor/patients/mine') {
        if (query.toString() !== 'include=activity') return null;
        return json(me.role.patients.map((email) => {
          const { doctors, ...role } = byEmail.get(email).role;
          const item = { ...byEmail.get(email), role };
          return api.oldList ? item : { ...item, activity: summary() };
        }));
      }
      if (at === 'GET /user/doctor/patients/search') {
        const q = query.get('q').toLowerCase();
        return json({
          query: query.get('q'),
          results: [...byEmail.values()].filter((other) => !Array.isArray(other.role.patients) &&
            `${other.name} ${other.surname}`.toLowerCase().includes(q)),
        });
      }
      if (at === 'POST /user/doctor/patients/assign') {
        me.role.patients.push(...input().patients);
        return json(me);
      }
      if (at === 'POST /user/doctor/patients/unassign') {
        const gone = input().patients;
        me.role.patients = me.role.patients.filter((email) => !gone.includes(email));
        return json(me);
      }
      const own = (email) => me.role.patients.includes(email);
      if (method === 'GET' && path.startsWith('/user/') && own(path.slice(6))) {
        if (query.toString() !== 'graphs=false') return null;
        return json(record(byEmail.get(path.slice(6))));
      }
      if (method === 'GET' && path.startsWith('/report/') && own(path.slice(8))) {
        return { status: 200, body: PDF, type: 'application/pdf' };
      }
      return null;
    }

    if (at === 'GET /question/daily' || at === 'GET /question/diary') {
      return json({
        id: '22222222-2222-4222-8222-222222222222', text: 'Com ha anat el dia de prova?',
        question_type: 'speech', difficulty: 1,
      });
    }
    if (at === 'POST /transcription/chunk') {
      return json({ status: 'accepted', partial_text: '', analysis: {} });
    }
    if (at === 'POST /transcription/complete') {
      return json({
        status: 'completed', transcription: 'Transcripció inventada de prova.',
        question_id: input().question_id, analysis: {},
      });
    }
    if (at === 'GET /activity') {
      const title = query.get('title');
      if (title) return ACTIVITY_TITLES.includes(title) ? json([activity(title)]) : null;
      return json(ACTIVITY_TITLES.map(activity));
    }
    if (at === 'GET /activity/recommended') return json(activity('Memory Animals'));
    if (at === 'POST /activity/complete') {
      const done = input();
      return json({
        patient: me, activity: activity('Memory Animals'), completed_at: ago(0),
        score: done.score, seconds_to_finish: done.seconds_to_finish,
      });
    }
    if (at === 'POST /qr') return { status: 200, body: PNG, type: 'image/png' };
    return null;
  }

  await context.route(/^https?:/, async (route) => {
    const request = route.request();
    const url = new URL(request.url());
    if (url.origin === ORIGIN) return route.continue();
    if (url.origin !== API) {
      api.problems.push(`outside host: ${url.href}`);
      return route.abort();
    }
    const cors = {
      'access-control-allow-origin': ORIGIN,
      'access-control-allow-headers': 'authorization, content-type, accept',
      'access-control-allow-methods': 'GET, POST, PUT, PATCH, DELETE',
    };
    if (request.method() === 'OPTIONS') return route.fulfill({ status: 204, headers: cors });

    const bearer = /^Bearer (.+)$/.exec(request.headers().authorization ?? '')?.[1];
    const user = tokens.get(bearer);
    const entry = {
      method: request.method(),
      path: decodeURIComponent(url.pathname).replace(/^\/api\/v1/, ''),
      query: url.searchParams,
      type: request.headers()['content-type'] ?? '',
      body: request.postDataBuffer(),
      user,
    };
    api.log.push(entry);
    const at = `${entry.method} ${entry.path}`;
    if (bearer && !user) api.problems.push(`a token this server never gave (${bearer.slice(0, 12)}): ${at}`);
    if (user && api.retired.has(user)) api.problems.push(`token of signed-out ${user}: ${at}`);

    const matches = (rule) => rule.method === entry.method && rule.path.test(entry.path);
    const hold = api.holds.find(matches);
    if (hold) await hold.until;
    const fault = api.faults.find((rule) => matches(rule) && rule.times !== 0);
    if (fault) {
      if (fault.times) fault.times--;
      if (fault.abort) return route.abort();
      return route.fulfill({ status: fault.status, headers: cors, contentType: 'text/html', body: fault.body ?? '' });
    }

    const reply = url.pathname.startsWith('/api/v1/') ? answer(entry) : null;
    if (!reply) {
      api.problems.push(`unknown or refused: ${at}?${url.searchParams} as ${user ?? 'nobody'}`);
      return route.fulfill({ status: 404, headers: cors, body: '' });
    }
    return route.fulfill({
      status: reply.status, headers: cors, contentType: reply.type, body: reply.body,
    });
  });
  return api;
}

module.exports = { fakeApi, multipart, PASSWORD, ORIGIN };
