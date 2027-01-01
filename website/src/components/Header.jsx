import { useEffect, useRef } from 'react';
import { Link } from 'react-router-dom';
import { BrandMark } from './BrandMark.jsx';

const clockAt = (minutes) => {
  const h = Math.floor(minutes / 60);
  return `${((h + 11) % 12) + 1}:${String(minutes % 60).padStart(2, '0')} ${h < 12 ? 'am' : 'pm'}`;
};

/** Reads each section's own time, so the clock always agrees with the page. */
function useScrollClock(ref) {
  useEffect(() => {
    let frame = 0;
    const update = () => {
      frame = 0;
      const line = window.innerHeight * 0.4;
      const stops = [...document.querySelectorAll('.time')].map((el) => {
        const [, h, m, half] = el.textContent.match(/(\d+):(\d+) (am|pm)/);
        return { y: el.getBoundingClientRect().top, t: ((h % 12) + (half === 'pm' ? 12 : 0)) * 60 + +m };
      });
      if (!stops.length) return;
      let minutes = stops[0].t;
      for (let i = 0; i < stops.length; i += 1) {
        const a = stops[i];
        const b = stops[i + 1];
        if (a.y > line) break;
        minutes = b ? a.t + (b.t - a.t) * Math.min(1, (line - a.y) / (b.y - a.y)) : a.t;
      }
      const atEnd = window.innerHeight + window.scrollY >= document.documentElement.scrollHeight - 4;
      if (window.scrollY < 8) minutes = stops[0].t;
      else if (atEnd) minutes = stops[stops.length - 1].t;
      const text = clockAt(Math.round(minutes / 5) * 5);
      if (ref.current && ref.current.textContent !== text) ref.current.textContent = text;
    };
    const queue = () => {
      if (!frame) frame = requestAnimationFrame(update);
    };
    window.addEventListener('scroll', queue, { passive: true });
    window.addEventListener('resize', queue, { passive: true });
    update();
    return () => {
      cancelAnimationFrame(frame);
      window.removeEventListener('scroll', queue);
      window.removeEventListener('resize', queue);
    };
  }, [ref]);
}

function Clock() {
  const ref = useRef(null);
  useScrollClock(ref);
  return (
    <span className="clock" aria-hidden="true" ref={ref}>
      7:00 am
    </span>
  );
}

export function Header({ clock = false }) {
  return (
    <header className="head">
      <Link className="brand" to="/" aria-label="TickPocket home">
        <BrandMark />
        TickPocket
      </Link>
      {clock && <Clock />}
      <Link className="btn btn-red" to="/#remind">
        Remind me
      </Link>
    </header>
  );
}
