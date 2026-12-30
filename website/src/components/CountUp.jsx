import { useEffect, useRef, useState } from 'react';
import { usePrefersReducedMotion } from './Reveal.jsx';

export function formatRupees(n) {
  const s = String(Math.round(n));
  if (s.length <= 3) return `₹${s}`;
  let head = s.slice(0, -3);
  let tail = s.slice(-3);
  while (head.length > 2) {
    tail = `${head.slice(-2)},${tail}`;
    head = head.slice(0, -2);
  }
  return `₹${head ? `${head},${tail}` : tail}`;
}

export function CountUp({ target, className = '' }) {
  const ref = useRef(null);
  const reduced = usePrefersReducedMotion();
  const [value, setValue] = useState(target);

  useEffect(() => {
    if (reduced) {
      setValue(target);
      return;
    }
    const el = ref.current;
    if (!el || !('IntersectionObserver' in window)) {
      setValue(target);
      return;
    }
    // Only count up from 0 if the band starts below the fold; avoid flashing ₹0 above the fold.
    const rect = el.getBoundingClientRect();
    if (rect.top < window.innerHeight) {
      setValue(target);
      return;
    }
    let rafId = 0;
    const io = new IntersectionObserver(
      (entries) => {
        if (!entries.some((e) => e.isIntersecting)) return;
        io.disconnect();
        const start = performance.now();
        const duration = 680;
        const step = (now) => {
          const t = Math.min(1, (now - start) / duration);
          const eased = 1 - Math.pow(1 - t, 3);
          setValue(target * eased);
          if (t < 1) rafId = requestAnimationFrame(step);
        };
        rafId = requestAnimationFrame(step);
      },
      { threshold: 0.2 },
    );
    io.observe(el);
    return () => {
      io.disconnect();
      if (rafId) cancelAnimationFrame(rafId);
    };
  }, [target, reduced]);

  return (
    <b ref={ref} className={`count-num${className ? ` ${className}` : ''}`}>
      {formatRupees(value)}
    </b>
  );
}
