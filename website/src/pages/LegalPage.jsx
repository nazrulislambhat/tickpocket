import { useEffect } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { BrandMark } from '../components/BrandMark.jsx';
import { Footer } from '../components/Footer.jsx';
import legalPages from '../data/legalPages.json';

export function LegalPage({ slug }) {
  const data = legalPages[slug];
  const navigate = useNavigate();

  useEffect(() => {
    if (!data) return;
    document.title = `${data.title} - TickPocket`;
    const metaDesc = document.querySelector('meta[name="description"]');
    if (metaDesc) metaDesc.setAttribute('content', data.description);
    const themeMeta = document.querySelector('meta[name="theme-color"]');
    if (themeMeta) themeMeta.setAttribute('content', '#C5161D');
  }, [data]);

  const handleBodyClick = (e) => {
    const anchor = e.target.closest('a');
    if (!anchor) return;
    const href = anchor.getAttribute('href');
    if (href && href.startsWith('/') && !href.startsWith('//')) {
      e.preventDefault();
      navigate(href);
    }
  };

  if (!data) return null;

  return (
    <div className="legal-shell">
      <a className="skip" href="#main">
        Skip to the page
      </a>
      <header className="legal-top">
        <div className="wrap">
          <Link className="legal-brand" to="/" aria-label="TickPocket home">
            <BrandMark mono />
            TickPocket
          </Link>
        </div>
      </header>

      <main id="main" style={{ flex: 1, display: 'flex', flexDirection: 'column' }}>
        <div className="legal-title">
          <div className="wrap">
            <h1>{data.title}</h1>
            {data.updated && <p>Last updated {data.updated}</p>}
          </div>
        </div>

        <div className="legal-paper">
          <div className="wrap legal-grid">
            {data.updated && data.toc.length > 0 && (
              <nav className="legal-toc" aria-label="On this page">
                <ul>
                  {data.toc.map((item) => (
                    <li key={item.id}>
                      <a href={`#${item.id}`}>{item.label}</a>
                    </li>
                  ))}
                </ul>
              </nav>
            )}
            <article
              className="legal-text"
              onClick={handleBodyClick}
              dangerouslySetInnerHTML={{ __html: data.bodyHtml }}
            />
          </div>
        </div>
      </main>

      <Footer legal />
    </div>
  );
}
