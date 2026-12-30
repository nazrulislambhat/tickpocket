import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { BrandMark } from './BrandMark.jsx';

export const WEB_URL = 'https://app.tickpocket.com';
export const APK_URL = 'https://github.com/nazrulislambhat/tickpocket/releases/latest/download/tickpocket.apk';

export function Header() {
  const [scrolled, setScrolled] = useState(false);
  const [progress, setProgress] = useState(0);

  useEffect(() => {
    let ticking = false;
    const onScroll = () => {
      if (ticking) return;
      ticking = true;
      requestAnimationFrame(() => {
        const y = window.scrollY || 0;
        const max = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
        setScrolled(y > 10);
        setProgress(Math.min(1, y / max));
        ticking = false;
      });
    };
    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onScroll, { passive: true });
    onScroll();
    return () => {
      window.removeEventListener('scroll', onScroll);
      window.removeEventListener('resize', onScroll);
    };
  }, []);

  return (
    <header className={`site-head${scrolled ? ' is-scrolled' : ''}`}>
      <div className="wrap nav">
        <Link className="brand" to="/" aria-label="TickPocket home">
          <BrandMark />
          TickPocket
        </Link>
        <nav className="nav-links" aria-label="Primary">
          <a href="#how">How it works</a>
          <a href="#cycles">Card cycles</a>
          <a href="#summary">Month-end</a>
          <Link to="/privacy">Privacy</Link>
        </nav>
        <a className="btn btn-ink btn-sm" href={WEB_URL}>
          Open web app
        </a>
      </div>
      <div className="scroll-rail" aria-hidden="true">
        <span style={{ transform: `scaleX(${progress})` }} />
      </div>
    </header>
  );
}
