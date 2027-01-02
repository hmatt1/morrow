// Twelve taps, as in the game. Nothing is kept, and nothing is sent.
const egg = document.querySelector('.egg'), cracks = egg.querySelectorAll('.crack'), says = document.querySelector('#says');
const moves = ['left', 'right', 'hop'];
let taps = 0, last = '';

function tap() {
  if (taps >= 12) return;
  taps += 1;
  for (const c of cracks) if (Number(c.dataset.at) <= taps) c.classList.add('on');
  const move = moves.filter((m) => m !== last)[Math.floor(Math.random() * 2)];
  last = move;
  egg.classList.remove('waits', ...moves);
  void egg.getBoundingClientRect(); // so that the same movement can begin anew
  egg.classList.add(move);
  if (taps === 8) says.textContent = 'Somebody looks out.';
  if (taps === 12) {
    egg.classList.add('open');
    egg.setAttribute('aria-label', 'Somebody has hatched');
    egg.removeAttribute('role');
    document.querySelector('#title').textContent = 'There’s somebody.';
    says.textContent = 'It has never seen anything before. You’re the first.';
  }
}

egg.addEventListener('pointerdown', tap);
egg.addEventListener('keydown', (e) => {
  if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); if (!e.repeat) tap(); }
});
// A screen reader clicks without a pointer.
egg.addEventListener('click', (e) => { if (e.detail === 0) tap(); });
