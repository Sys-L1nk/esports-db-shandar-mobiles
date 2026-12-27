// Intro screens. Only shows, pages and hides the overlay; the app itself is in app.js.

(function () {
  const intro = document.getElementById('intro');
  if (!intro) return;

  const slides = [...intro.querySelectorAll('.slide')];
  const dots = [...document.querySelectorAll('#intro-dots [data-go]')];
  const prev = document.getElementById('intro-prev');
  const next = document.getElementById('intro-next');
  const count = document.getElementById('intro-count');
  let current = 0;

  function go(index) {
    current = Math.max(0, Math.min(slides.length - 1, index));
    slides.forEach((s, i) => {
      s.classList.toggle('active', i === current);
      s.classList.toggle('before', i < current);
      if (i !== current) s.classList.remove('play');
    });
    const active = slides[current];
    void active.offsetWidth;
    active.classList.add('play');
    dots.forEach((d, i) => d.classList.toggle('on', i === current));
    prev.disabled = current === 0;
    next.disabled = current === slides.length - 1;
    intro.classList.toggle('on-last', current === slides.length - 1);
    count.textContent = `0${current + 1} / 0${slides.length}`;
  }

  function closeIntro() {
    if (!document.body.classList.contains('intro-open')) return;
    intro.classList.add('leaving');
    setTimeout(() => {
      document.body.classList.remove('intro-open');
      intro.classList.remove('leaving');
    }, 450);
  }

  function openIntro() {
    document.body.classList.add('intro-open');
    go(0);
  }

  prev.addEventListener('click', () => go(current - 1));
  next.addEventListener('click', () => go(current + 1));
  dots.forEach((d) => d.addEventListener('click', () => go(Number(d.dataset.go))));
  document.getElementById('intro-skip').addEventListener('click', closeIntro);
  document.getElementById('intro-enter').addEventListener('click', closeIntro);
  document.getElementById('intro-sql').addEventListener('click', closeIntro);
  document.getElementById('show-intro').addEventListener('click', openIntro);
  document.addEventListener('keydown', (e) => {
    if (!document.body.classList.contains('intro-open')) return;
    if (e.key === 'Escape') closeIntro();
    if (e.key === 'ArrowRight') go(current + 1);
    if (e.key === 'ArrowLeft') go(current - 1);
  });

  requestAnimationFrame(() => go(0));
})();
