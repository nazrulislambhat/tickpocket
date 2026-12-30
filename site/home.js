(() => {
  'use strict';
  const root = document.documentElement;
  const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  root.classList.add('has-js');

  const head = document.getElementById('site-head');
  const scrollBar = document.getElementById('scroll-bar');
  const sandbox = document.getElementById('sandbox');
  const phone = document.getElementById('demo-phone');
  const sheet = document.getElementById('demo-sheet');

  // Enable card-cycle progress bar fill after first paint.
  requestAnimationFrame(() => root.classList.add('is-ready'));

  // Scroll hairline, sticky header shadow, and subtle sandbox parallax.
  let ticking = false;
  const onScroll = () => {
    if (ticking) return;
    ticking = true;
    requestAnimationFrame(() => {
      const y = window.scrollY || 0;
      const max = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
      if (head) head.classList.toggle('is-scrolled', y > 10);
      if (scrollBar) scrollBar.style.transform = `scaleX(${Math.min(1, y / max)})`;

      if (!reduced && sandbox && phone && sheet && window.innerWidth >= 720) {
        const rect = sandbox.getBoundingClientRect();
        const progress = Math.max(-1, Math.min(1, (rect.top + rect.height * 0.5 - window.innerHeight * 0.5) / window.innerHeight));
        phone.style.transform = `translate3d(0, ${(progress * -16).toFixed(1)}px, 0)`;
        sheet.style.transform = `translate3d(0, ${(progress * 10).toFixed(1)}px, 0)`;
      } else if (phone && sheet) {
        phone.style.transform = '';
        sheet.style.transform = '';
      }
      ticking = false;
    });
  };
  window.addEventListener('scroll', onScroll, { passive: true });
  window.addEventListener('resize', onScroll, { passive: true });
  onScroll();

  // Indian rupee formatter (e.g. 43300 -> ₹43,300).
  const inr = (n) => {
    const s = String(Math.round(n));
    if (s.length <= 3) return '₹' + s;
    let headPart = s.slice(0, -3);
    let tail = s.slice(-3);
    while (headPart.length > 2) {
      tail = headPart.slice(-2) + ',' + tail;
      headPart = headPart.slice(0, -2);
    }
    return '₹' + (headPart ? headPart + ',' + tail : tail);
  };

  // One-shot tabular count-up when summary band enters view.
  const runCount = (el) => {
    const target = Number(el.dataset.count || 0);
    if (!target || reduced) {
      el.textContent = inr(target);
      return;
    }
    const start = performance.now();
    const duration = 680;
    const step = (now) => {
      const t = Math.min(1, (now - start) / duration);
      const eased = 1 - Math.pow(1 - t, 3);
      el.textContent = inr(target * eased);
      if (t < 1) requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
  };

  // Scroll-triggered reveals.
  const reveals = document.querySelectorAll('.reveal');
  if (reduced || !('IntersectionObserver' in window)) {
    reveals.forEach((el) => el.classList.add('is-in'));
    document.querySelectorAll('.count-num').forEach((el) => {
      el.textContent = inr(Number(el.dataset.count || 0));
    });
  } else {
    const io = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (!entry.isIntersecting) return;
        entry.target.classList.add('is-in');
        entry.target.querySelectorAll('.count-num').forEach(runCount);
        io.unobserve(entry.target);
      });
    }, { threshold: 0.16, rootMargin: '0px 0px -40px 0px' });
    reveals.forEach((el) => io.observe(el));
  }

  // Live Keep / Cancel interaction inside hero phone card.
  if (phone) {
    const views = {
      ask: phone.querySelector('.ph-ask'),
      kept: phone.querySelector('.ph-kept'),
      cancelled: phone.querySelector('.ph-cancelled'),
    };
    const show = (next) => {
      phone.dataset.state = next;
      Object.entries(views).forEach(([k, el]) => {
        if (el) el.hidden = k !== next;
      });
    };
    phone.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-demo]');
      if (!btn) return;
      const action = btn.dataset.demo;
      if (action === 'keep') show('kept');
      else if (action === 'cancel') show('cancelled');
      else show('ask');
    });
  }

  // Interactive statement-cycle demo (before vs after close day).
  const stage = document.getElementById('cycle-stage');
  const note = document.getElementById('cycle-note');
  const badge = document.getElementById('cycle-badge');
  const item = document.getElementById('cycle-item');
  const sub = document.getElementById('cycle-sub');
  const due = document.getElementById('cycle-due');
  const tabs = document.querySelectorAll('.cyc-tab');
  if (stage && tabs.length) {
    tabs.forEach((btn) => {
      btn.addEventListener('click', () => {
        const mode = btn.dataset.cycle;
        stage.dataset.mode = mode;
        tabs.forEach((b) => {
          const on = b === btn;
          b.classList.toggle('is-on', on);
          b.setAttribute('aria-pressed', String(on));
        });
        if (mode === 'after') {
          note.innerHTML = 'After the 20 Mar close — Cloud backup (₹250) automatically rolls into the <strong>5 May</strong> bill.';
          badge.textContent = '5 May bill';
          item.textContent = 'Cloud backup · ₹250';
          sub.textContent = '25 Mar charge · rolls into next cycle';
          due.textContent = 'Due 5 May';
        } else {
          note.innerHTML = 'Before the 20 Mar close — Gym (₹1,499) is included in the <strong>5 Apr</strong> bill, with a reminder 3 days early.';
          badge.textContent = '5 Apr bill';
          item.textContent = 'Gym · ₹1,499';
          sub.textContent = '8 Mar charge · inside open cycle';
          due.textContent = 'Due 5 Apr';
        }
      });
    });
  }
})();
