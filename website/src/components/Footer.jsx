import { Link, useLocation } from 'react-router-dom';
import { useMotion } from '../hooks/useMotion.jsx';

const LINKS = [
  { to: '/building', label: 'What we’re building' },
  { to: '/ideas', label: 'Ideas' },
  { to: '/privacy', label: 'Privacy' },
  { to: '/terms', label: 'Terms' },
  { to: '/support', label: 'Support' },
  { to: '/delete-account', label: 'Delete account' },
];

export function Footer({ motion = false }) {
  const { pathname } = useLocation();
  const { paused, reduced, toggle } = useMotion();
  return (
    <footer className="foot">
      <div className="foot-in">
        <p>
          A <a href="https://stacknothing.com">StackNothing</a> product
        </p>
        <nav aria-label="All pages">
          {LINKS.map((l) => (
            <Link key={l.to} to={l.to} aria-current={pathname === l.to ? 'page' : undefined}>
              {l.label}
            </Link>
          ))}
          {motion && !reduced && (
            <button type="button" onClick={toggle}>
              {paused ? 'Play animations' : 'Pause animations'}
            </button>
          )}
        </nav>
      </div>
    </footer>
  );
}
