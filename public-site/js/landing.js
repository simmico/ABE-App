(function () {
  'use strict';

  const heroStage = document.getElementById('hero-stage');
  const drawnStage = document.getElementById('protection');
  const fitTarget = document.getElementById('fit-wordmark');

  if (!heroStage && !drawnStage && !fitTarget) {
    return;
  }

  document.documentElement.classList.add('js');

  const clamp = (v, min = 0, max = 1) => Math.min(max, Math.max(min, v));
  const lerp = (a, b, t) => a + (b - a) * t;
  const range = (v, a, b) => clamp((v - a) / (b - a));
  const easeOutCubic = (t) => 1 - Math.pow(1 - t, 3);
  const reducedMotion =
    typeof window.matchMedia === 'function' &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  function pinProgress(el) {
    const rect = el.getBoundingClientRect();
    const vh = Math.max(1, window.innerHeight);
    return { p: clamp(-rect.top / Math.max(1, rect.height - vh)), rect, vh };
  }

  /* ---------- Scroll Reveals (patterns/reveals.md) ---------- */
  function initReveals() {
    const targets = document.querySelectorAll('[data-reveal]');
    if (!targets.length) return;

    if (!('IntersectionObserver' in window) || reducedMotion) {
      targets.forEach((el) => el.classList.add('is-in'));
      return;
    }

    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (!entry.isIntersecting) return;
          entry.target.classList.add('is-in');
          io.unobserve(entry.target);
        });
      },
      { rootMargin: '0px 0px -8% 0px' }
    );

    targets.forEach((el) => io.observe(el));
  }

  /* ---------- Fitted Edge-to-Edge Wordmark (patterns/type.md) ---------- */
  function initFitWordmark(el) {
    if (!el || !el.parentElement) return;
    const parent = el.parentElement;
    const probe = 100;

    const fit = () => {
      if (parent.clientWidth === 0) return;
      el.style.fontSize = probe + 'px';
      const natural = el.offsetWidth;
      if (natural > 0) {
        const size = Math.min(260, (probe * (parent.clientWidth * 0.92)) / natural);
        el.style.fontSize = size.toFixed(1) + 'px';
      }
    };

    fit();
    if (document.fonts && document.fonts.ready) {
      document.fonts.ready.then(fit);
    }
    if ('ResizeObserver' in window) {
      new ResizeObserver(fit).observe(parent);
    } else {
      window.addEventListener('resize', fit);
    }
  }

  /* ---------- Scroll Moment 1: Centre Lookbook Stack -> Fan Out Hero ---------- */
  const heroMark = document.getElementById('hero-mark');
  const heroCopy = document.getElementById('hero-copy');
  const heroCards = heroStage
    ? {
        c1: heroStage.querySelector('[data-card="c1"]'),
        c2: heroStage.querySelector('[data-card="c2"]'),
        c3: heroStage.querySelector('[data-card="c3"]'),
        c4: heroStage.querySelector('[data-card="c4"]'),
      }
    : null;

  let lastHeroP = -1;
  function updateHero() {
    if (!heroStage || !heroCards) return;
    const { p, rect, vh } = pinProgress(heroStage);
    if (rect.bottom < 0 || rect.top > vh + 100) return;
    if (Math.abs(p - lastHeroP) < 0.0001) return;
    lastHeroP = p;

    const isMob = window.innerWidth < 820;
    const fan = easeOutCubic(range(p, 0.04, 0.62));
    const sx = isMob ? 36 : 33;
    const sy = isMob ? 33 : 22;

    const map = {
      c1: { x: -sx, y: -sy, r0: -6, r1: -2 },
      c2: { x: sx, y: -sy, r0: 5, r1: 2 },
      c3: { x: -sx * 0.94, y: sy, r0: -3, r1: -1.5 },
      c4: { x: sx * 0.94, y: sy, r0: 2.5, r1: 1.5 },
    };

    Object.keys(map).forEach((key) => {
      const el = heroCards[key];
      const cfg = map[key];
      if (!el) return;
      const x = lerp(0, cfg.x, fan);
      const y = lerp(0, cfg.y, fan);
      const rot = lerp(cfg.r0, cfg.r1, fan);
      const sc = lerp(1, isMob ? 0.8 : 0.94, fan);
      el.style.transform =
        'translate3d(' +
        x.toFixed(2) +
        'vw, ' +
        y.toFixed(2) +
        'vh, 0) rotate(' +
        rot.toFixed(2) +
        'deg) scale(' +
        sc.toFixed(3) +
        ')';
      el.style.opacity = String(isMob ? lerp(1, 0.88, fan) : 1);
    });

    if (heroMark) {
      const mOut = range(p, 0.12, 0.34);
      heroMark.style.opacity = String(1 - mOut);
      heroMark.style.transform = 'translate3d(0, ' + (-mOut * 6).toFixed(2) + 'vh, 0)';
    }

    if (heroCopy) {
      const cIn = easeOutCubic(range(p, isMob ? 0.36 : 0.28, 0.64));
      heroCopy.style.opacity = String(cIn);
      heroCopy.style.transform = 'translate3d(0, ' + lerp(3, 0, cIn).toFixed(2) + 'vh, 0)';
      heroCopy.style.filter = !reducedMotion && cIn < 0.99 ? 'blur(' + ((1 - cIn) * 4).toFixed(2) + 'px)' : '';
    }
  }

  /* ---------- Scroll Moment 2: Self-Drawing Booking Protection Path ---------- */
  const DRAWN_STEPS = [
    {
      title: '01. Exact Look Pricing from R250',
      body: 'Every look listing locks in its base ZAR price, exact chair duration, and optional add-on switches before checkout.',
    },
    {
      title: '02. Verified Commercial Studios Only',
      body: 'Every booking takes place at a verified salon or Empty Chair partner studio in Cape Town or Johannesburg. Zero house calls.',
    },
    {
      title: '03. Biometric + 4-Digit Client Start PIN',
      body: 'An appointment only starts after the artist passes biometric verification and enters your private 4-digit start PIN.',
    },
    {
      title: '04. Live In-App Photo & Weekly Peach Payouts',
      body: 'Completion requires a live in-app camera photo (gallery disabled), settling cleanly via Peach Payments into a 3-line ledger.',
    },
  ];

  const drawnLegs = drawnStage ? Array.from(drawnStage.querySelectorAll('.drawn-legs path')) : [];
  const drawnRider = document.getElementById('drawn-rider');
  const drawnCounter = document.getElementById('drawn-counter');
  const drawnTitle = document.getElementById('drawn-title');
  const drawnBody = document.getElementById('drawn-body');
  const drawnBars = Array.from(document.querySelectorAll('#drawn-bars span'));
  let lastDrawnP = -1;
  let lastDrawnStep = -1;

  function updateDrawn() {
    if (!drawnStage || !drawnLegs.length) return;
    const { p, rect, vh } = pinProgress(drawnStage);
    if (rect.bottom < 0 || rect.top > vh + 100) return;
    if (Math.abs(p - lastDrawnP) < 0.0001) return;
    lastDrawnP = p;

    const u = range(p, 0.05, 0.92) * drawnLegs.length;
    const active = clamp(Math.floor(u), 0, drawnLegs.length - 1);

    drawnLegs.forEach((path, i) => {
      const k = easeOutCubic(clamp(u - i));
      path.style.strokeDashoffset = String(1 - k);
      if (i === active && drawnRider && typeof path.getTotalLength === 'function') {
        const pt = path.getPointAtLength(path.getTotalLength() * k);
        drawnRider.setAttribute('transform', 'translate(' + pt.x.toFixed(1) + ' ' + pt.y.toFixed(1) + ')');
      }
    });

    if (active !== lastDrawnStep) {
      lastDrawnStep = active;
      if (drawnCounter) drawnCounter.textContent = '0' + String(active + 1) + ' / 04';
      if (drawnTitle) drawnTitle.textContent = DRAWN_STEPS[active].title;
      if (drawnBody) drawnBody.textContent = DRAWN_STEPS[active].body;
      drawnBars.forEach((bar, idx) => {
        bar.classList.toggle('is-on', idx <= active);
      });
    }
  }

  /* ---------- Single rAF Scroll Loop ---------- */
  function tick() {
    updateHero();
    updateDrawn();
    window.requestAnimationFrame(tick);
  }

  window.addEventListener('resize', () => {
    lastHeroP = -1;
    lastDrawnP = -1;
  });

  initReveals();
  initFitWordmark(fitTarget);
  updateHero();
  updateDrawn();
  window.requestAnimationFrame(tick);
})();
