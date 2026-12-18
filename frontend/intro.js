// Intro screen. Only shows and hides the overlay; the app itself is in app.js.

(function () {
  const intro = document.getElementById('intro');
  if (!intro) return;

  function closeIntro() {
    if (!document.body.classList.contains('intro-open')) return;
    intro.classList.add('leaving');
    setTimeout(() => {
      document.body.classList.remove('intro-open');
      intro.classList.remove('leaving');
    }, 450);
  }

  function openIntro() {
    intro.classList.remove('play');
    document.body.classList.add('intro-open');
    void intro.offsetWidth;
    intro.classList.add('play');
  }

  document.getElementById('intro-enter').addEventListener('click', closeIntro);
  document.getElementById('intro-sql').addEventListener('click', closeIntro);
  document.getElementById('show-intro').addEventListener('click', openIntro);
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape') closeIntro(); });

  requestAnimationFrame(() => intro.classList.add('play'));
})();
