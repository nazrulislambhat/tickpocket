import { Link, useLocation } from 'react-router-dom';

const FOOTER_LINKS = [
  { to: '/privacy', label: 'Privacy' },
  { to: '/terms', label: 'Terms' },
  { to: '/support', label: 'Support' },
  { to: '/delete-account', label: 'Delete account' },
];

export function Footer({ legal = false }) {
  const { pathname } = useLocation();
  const content = (
    <>
      <span>
        <strong>TickPocket</strong> · © 2026
      </span>
      <nav aria-label="Help and policies">
        {FOOTER_LINKS.map((item) => (
          <Link
            key={item.to}
            to={item.to}
            aria-current={pathname === item.to ? 'page' : undefined}
          >
            {item.label}
          </Link>
        ))}
      </nav>
    </>
  );

  if (legal) {
    return (
      <footer className="legal-foot">
        <div className="wrap legal-foot-inner">{content}</div>
      </footer>
    );
  }

  return (
    <footer className="site-foot">
      <div className="wrap foot">{content}</div>
    </footer>
  );
}
