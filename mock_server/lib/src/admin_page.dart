/// The HR page: plain HTML and JavaScript that use the `/admin` endpoints.
///
/// Values are always inserted with `textContent`, never as HTML, because leave
/// reasons are typed by employees and could contain a script.
const adminPage = r'''
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>REBS HR Admin</title>
<style>
  :root { color-scheme: light dark; --line: #8884; --accent: #f59e0b; --ok: #15803d; --bad: #b91c1c; }
  @media (prefers-color-scheme: dark) { :root { --ok: #4ade80; --bad: #f87171; } }
  * { box-sizing: border-box; }
  body { font: 16px/1.5 system-ui, sans-serif; margin: 0 auto; max-width: 960px; padding: 24px 16px 64px; }
  h1 { font-size: 24px; margin: 0; }
  h2 { font-size: 18px; margin: 0 0 12px; }
  section { border: 1px solid var(--line); border-radius: 12px; margin-top: 24px; padding: 20px; }
  .scroll { overflow-x: auto; }
  table { border-collapse: collapse; width: 100%; }
  th, td { border-bottom: 1px solid var(--line); padding: 10px 12px 10px 0; text-align: left; vertical-align: top; }
  th { font-size: 14px; font-weight: 600; }
  td.reason { min-width: 160px; overflow-wrap: anywhere; }
  td.actions { white-space: nowrap; }
  form { display: grid; gap: 16px; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); margin-top: 20px; }
  form h3 { font-size: 16px; grid-column: 1 / -1; margin: 0; }
  label { display: block; font-size: 14px; font-weight: 600; }
  input { border: 1px solid #8889; border-radius: 8px; display: block; font: inherit; margin-top: 4px; padding: 8px 10px; width: 100%; }
  input:disabled { opacity: .6; }
  .buttons { display: flex; gap: 8px; grid-column: 1 / -1; }
  button { background: none; border: 1px solid #8889; border-radius: 8px; color: inherit; cursor: pointer; font: inherit; padding: 8px 14px; }
  button.main { background: var(--accent); border-color: var(--accent); color: #000; font-weight: 600; }
  button:disabled { cursor: default; opacity: .5; }
  .error { color: var(--bad); display: block; font-size: 14px; font-weight: 400; min-height: 0; }
  .approved { color: var(--ok); font-weight: 600; }
  .rejected { color: var(--bad); font-weight: 600; }
  .pending { font-weight: 600; }
  #message { margin: 12px 0 0; min-height: 24px; }
  [hidden] { display: none !important; }
</style>
</head>
<body>
<h1>REBS HR Admin</h1>
<p id="message" role="status"></p>

<form id="login" hidden>
  <label>HR access key
    <input name="key" type="password" autocomplete="off" required>
  </label>
  <div class="buttons"><button class="main">Open</button></div>
</form>

<main id="content" hidden>
  <section>
    <h2>Leave requests</h2>
    <div class="scroll"><table>
      <thead><tr><th>Employee</th><th>Leave</th><th>Dates</th><th>Reason</th><th>Status</th></tr></thead>
      <tbody id="leave"></tbody>
    </table></div>
    <p id="no-leave" hidden>No leave requests yet.</p>
  </section>

  <section>
    <h2>Employees</h2>
    <div class="scroll"><table>
      <thead><tr><th>ID</th><th>Name</th><th>Department</th><th>Check-in range</th><th></th></tr></thead>
      <tbody id="employees"></tbody>
    </table></div>
    <form id="employee" novalidate>
      <h3 id="employee-title">Add employee</h3>
      <label>Employee ID <input name="id" autocomplete="off"><span class="error"></span></label>
      <label>Name <input name="name" autocomplete="off"><span class="error"></span></label>
      <label>Department <input name="department" autocomplete="off"><span class="error"></span></label>
      <label>Check-in range (metres) <input name="radiusMetres" type="number" min="1" step="any" value="200"><span class="error"></span></label>
      <div class="buttons">
        <button class="main">Save employee</button>
        <button type="button" id="cancel-edit" hidden>Cancel</button>
      </div>
    </form>
  </section>

  <section>
    <h2>Office location</h2>
    <form id="office" novalidate>
      <label>Office name <input name="name" autocomplete="off"><span class="error"></span></label>
      <label>Latitude <input name="latitude" type="number" step="any"><span class="error"></span></label>
      <label>Longitude <input name="longitude" type="number" step="any"><span class="error"></span></label>
      <div class="buttons"><button class="main">Save office</button></div>
    </form>
  </section>
</main>

<script>
const $ = (id) => document.getElementById(id);
const keyInUrl = new URLSearchParams(location.hash.slice(1)).get('key');
let key = keyInUrl || sessionStorage.getItem('hr-key') || '';
if (keyInUrl) history.replaceState(null, '', location.pathname);
let editingId = null;
let lastLeave = '';

async function api(method, path, body) {
  let response;
  try {
    response = await fetch('/admin/' + path, {
      method,
      headers: { 'X-Admin-Key': key, 'Content-Type': 'application/json', 'ngrok-skip-browser-warning': 'true' },
      body: body && JSON.stringify(body),
    });
  } catch {
    throw { message: 'The server cannot be reached. Is it still running?' };
  }
  const json = await response.json().catch(() => ({}));
  if (response.status === 401) showLogin();
  if (!response.ok) throw json.error || { message: 'The server returned an error.' };
  return json;
}

function say(text, isError) {
  $('message').textContent = text;
  $('message').className = isError ? 'error' : '';
}

function showLogin() {
  key = '';
  sessionStorage.removeItem('hr-key');
  $('content').hidden = true;
  $('login').hidden = false;
}

function row(cells) {
  const tr = document.createElement('tr');
  for (const cell of cells) {
    const td = document.createElement('td');
    if (cell.className) td.className = cell.className;
    if (cell.nodes) td.append(...cell.nodes); else td.textContent = cell.text;
    tr.append(td);
  }
  return tr;
}

function button(text, label, onClick) {
  const b = document.createElement('button');
  b.textContent = text;
  b.setAttribute('aria-label', label);
  b.onclick = onClick;
  return b;
}

async function loadLeave() {
  const { requests } = await api('GET', 'leave/requests');
  const snapshot = JSON.stringify(requests);
  if (snapshot === lastLeave) return; // keeps focus while polling
  lastLeave = snapshot;
  $('no-leave').hidden = requests.length > 0;
  $('leave').replaceChildren(...requests.map((r) => {
    const status = r.status[0].toUpperCase() + r.status.slice(1);
    const about = `${r.employeeName}, ${r.startDate}`;
    return row([
      { text: `${r.employeeName} (${r.employeeId})` },
      { text: `${r.type === 'sick' ? 'Sick' : 'Casual'}, ${r.days} ${r.days === 1 ? 'day' : 'days'}` },
      { text: r.startDate === r.endDate ? r.startDate : `${r.startDate} to ${r.endDate}` },
      { text: r.reason, className: 'reason' },
      r.status === 'pending'
        ? { className: 'actions', nodes: [
            button('Approve', `Approve leave: ${about}`, () => decide(r, 'approve')), ' ',
            button('Reject', `Reject leave: ${about}`, () => decide(r, 'reject')),
          ] }
        : { text: status, className: r.status },
    ]);
  }));
}

async function decide(request, decision) {
  for (const b of $('leave').querySelectorAll('button')) b.disabled = true;
  try {
    await api('POST', 'leave/decision', { employeeId: request.employeeId, requestId: request.requestId, decision });
    say(`Leave for ${request.employeeName} ${decision === 'approve' ? 'approved' : 'rejected'}.`);
  } catch (e) {
    say(e.message, true);
  }
  lastLeave = ''; // always redraw, which enables the buttons again
  await loadLeave().catch((e) => say(e.message, true));
}

async function loadEmployees() {
  const { employees } = await api('GET', 'employees');
  $('employees').replaceChildren(...employees.map((e) => row([
    { text: e.id }, { text: e.name }, { text: e.department }, { text: `${e.radiusMetres} m` },
    { nodes: [button('Edit', `Edit ${e.name}`, () => editEmployee(e))] },
  ])));
}

function editEmployee(employee) {
  editingId = employee ? employee.id : null;
  const form = $('employee');
  form.reset();
  showErrors(form, {});
  if (employee) for (const [name, value] of Object.entries(employee)) form.elements[name].value = value;
  form.elements.id.disabled = !!employee;
  $('employee-title').textContent = employee ? `Edit ${employee.name}` : 'Add employee';
  $('cancel-edit').hidden = !employee;
  if (employee) form.elements.name.focus();
}

function showErrors(form, fields) {
  for (const input of form.querySelectorAll('input')) {
    const message = fields[input.name] || '';
    input.setAttribute('aria-invalid', message ? 'true' : 'false');
    input.nextElementSibling.textContent = message;
  }
}

/// Reads a form. Empty number fields become null, which the server refuses.
function values(form) {
  const result = {};
  for (const input of form.querySelectorAll('input')) {
    result[input.name] = input.type === 'number'
      ? (input.value === '' ? null : Number(input.value))
      : input.value;
  }
  return result;
}

async function save(form, action, done) {
  const submit = form.querySelector('button.main');
  submit.disabled = true;
  showErrors(form, {});
  try {
    const saved = await action();
    say(done(saved));
    return true;
  } catch (e) {
    showErrors(form, e.fields || {});
    say(e.message, true);
    return false;
  } finally {
    submit.disabled = false;
  }
}

$('employee').onsubmit = async (event) => {
  event.preventDefault();
  const form = event.target;
  const body = values(form);
  const saved = await save(form,
    () => editingId === null
      ? api('POST', 'employees', body)
      : api('PUT', 'employees/' + encodeURIComponent(editingId), body),
    (employee) => `${employee.name} saved.`);
  if (!saved) return;
  editEmployee(null);
  lastLeave = ''; // names in the leave list may have changed
  await Promise.all([loadEmployees(), loadLeave()]).catch((e) => say(e.message, true));
};

$('cancel-edit').onclick = () => editEmployee(null);

$('office').onsubmit = async (event) => {
  event.preventDefault();
  await save(event.target, () => api('PUT', 'office', values(event.target)), (office) => `${office.name} saved.`);
};

$('login').onsubmit = (event) => {
  event.preventDefault();
  key = event.target.elements.key.value.trim();
  open();
};

async function open() {
  if (!key) return showLogin();
  try {
    const office = await api('GET', 'office');
    sessionStorage.setItem('hr-key', key);
    for (const [name, value] of Object.entries(office)) $('office').elements[name].value = value;
    await Promise.all([loadLeave(), loadEmployees()]);
    $('login').hidden = true;
    $('content').hidden = false;
    say('');
  } catch (e) {
    say(e.message, true);
  }
}

// New requests appear without reloading the page.
setInterval(() => { if (!$('content').hidden) loadLeave().catch((e) => say(e.message, true)); }, 5000);
open();
</script>
</body>
</html>
''';
