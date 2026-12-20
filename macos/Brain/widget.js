'use strict';
const $ = id => document.getElementById(id);
const post = msg => window.webkit.messageHandlers.widget.postMessage(msg);
const CARD_Y = { brain: 0, capture: 128, drive: 269 };
const TITLES = { brain: 'Brain', capture: 'Quick capture', drive: 'Drive import' };
const RING = 2 * Math.PI * 23;
let closing;

function select(id) {
  for (const item of document.querySelectorAll('.item')) item.setAttribute('aria-pressed', String(item.dataset.id === id));
  for (const key of Object.keys(TITLES)) $('pane-' + key).hidden = key !== id;
  $('card-title').textContent = TITLES[id];
  const y = 'translateY(' + CARD_Y[id] + 'px)';
  $('card').style.transform = y;
  $('card-shape').style.transform = y;
}

function open() {
  clearTimeout(closing);
  post({ op: 'open' });
}
window.widgetOpened = () => requestAnimationFrame(() => {
  document.body.classList.add('open');
  requestAnimationFrame(() => document.body.classList.add('shown'));
});
function collapse() {
  document.body.classList.remove('shown');
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  closing = setTimeout(() => { document.body.classList.remove('open'); post({ op: 'closed' }); }, reduce ? 0 : 520);
}
window.widgetStats = ({ pages = 0, week = 0, capacity = 200 }) => {
  $('pages').textContent = pages.toLocaleString('en');
  $('week').textContent = (week > 0 ? '+' : '') + week.toLocaleString('en');
  const share = Math.max(0, Math.min(1, pages / capacity));
  $('ring').setAttribute('stroke-dasharray', (RING * share).toFixed(1) + ' ' + RING.toFixed(1));
  $('ring-label').textContent = Math.round(share * 100) + '%';
};

$('nub').onclick = open;
$('collapse').onclick = collapse;
addEventListener('keydown', e => { if (e.key === 'Escape' && document.body.classList.contains('open')) collapse(); });
for (const item of document.querySelectorAll('.item')) item.onclick = () => select(item.dataset.id);
$('search-form').onsubmit = e => { e.preventDefault(); post({ op: 'search', text: $('q').value.trim() }); };
$('add').onclick = () => { post({ op: 'capture', text: $('note').value }); $('note').value = ''; };
$('drive').onclick = () => post({ op: 'drive' });
$('settings').onclick = () => post({ op: 'settings' });
select('brain');
