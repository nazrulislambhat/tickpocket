import { useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import { Footer } from '../components/Footer.jsx';
import { Header } from '../components/Header.jsx';
import legalPages from '../data/legalPages.json';
import { setPageDetails } from '../pageDetails.js';

export function LegalPage({ slug }) {
  const page = legalPages[slug];
  const navigate = useNavigate();

  useEffect(() => {
    setPageDetails({ title: `${page.title} - TickPocket`, description: page.description, colour: '#F8E4B8' });
  }, [page]);

  // The text is plain HTML, so its own links are handed to the router here.
  const followLink = (e) => {
    const href = e.target.closest('a')?.getAttribute('href');
    if (href?.startsWith('/') && !href.startsWith('//') && !e.metaKey && !e.ctrlKey && !e.shiftKey) {
      e.preventDefault();
      navigate(href);
    }
  };

  return (
    <div className="legal">
      <a className="skip" href="#main">
        Skip to the page
      </a>
      <Header />
      <main id="main">
        <div className="legal-title">
          <div className="sun" aria-hidden="true" />
          <div className="legal-wrap">
            <h1>{page.title}</h1>
            {page.updated && <p>Last updated {page.updated}</p>}
          </div>
        </div>
        <div className="legal-wrap legal-grid">
          {page.updated && page.toc.length > 0 && (
            <nav className="legal-toc" aria-label="On this page">
              <ul>
                {page.toc.map((item) => (
                  <li key={item.id}>
                    <a href={`#${item.id}`}>{item.label}</a>
                  </li>
                ))}
              </ul>
            </nav>
          )}
          <article className="legal-text" onClick={followLink} dangerouslySetInnerHTML={{ __html: page.bodyHtml }} />
        </div>
      </main>
      <Footer />
    </div>
  );
}
