import { useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { Footer } from '../components/Footer.jsx';
import { Header } from '../components/Header.jsx';
import { PageHead } from '../components/PageHead.jsx';
import { listIdeas, suggestIdea, voteIdea } from '../lib.js';
import { setPageDetails } from '../pageDetails.js';

const TITLE_MAX = 90;
const DETAILS_MAX = 600;

function SuggestForm() {
  const [title, setTitle] = useState('');
  const [details, setDetails] = useState('');
  const [state, setState] = useState('idle');
  const [error, setError] = useState('');
  const first = useRef(null);
  const trap = useRef(null);
  const again = useRef(null);

  const submit = async (e) => {
    e.preventDefault();
    if (state === 'sending') return;
    if (title.trim().length < 3) {
      setError('Please describe your idea in a few words.');
      first.current.focus();
      return;
    }
    setError('');
    setState('sending');
    try {
      // People never see this field. Only bots fill it in.
      if (!trap.current.value) await suggestIdea(title, details);
      setState('sent');
      setTitle('');
      setDetails('');
      requestAnimationFrame(() => again.current?.focus());
    } catch {
      setState('idle');
      setError('That didn’t send. Your words are still here, so check your internet and try again.');
    }
  };

  if (state === 'sent') {
    return (
      <div className="suggest suggest-sent">
        <p role="status">Thank you. We’ll read it, and if it fits TickPocket we’ll open it for votes.</p>
        <button type="button" className="btn btn-line" ref={again} onClick={() => setState('idle')}>
          Suggest another
        </button>
      </div>
    );
  }

  return (
    <form className="suggest" onSubmit={submit} noValidate>
      <div>
        <label htmlFor="idea">Your idea</label>
        <input
          ref={first}
          id="idea"
          type="text"
          maxLength={TITLE_MAX}
          placeholder="Show the weather next to my day"
          autoComplete="off"
          value={title}
          aria-invalid={error ? true : undefined}
          aria-describedby="idea-note"
          onChange={(e) => {
            setTitle(e.target.value);
            setError('');
          }}
        />
      </div>
      <div>
        <label htmlFor="why">
          When would you use it? <span>Optional</span>
        </label>
        <textarea id="why" rows={3} maxLength={DETAILS_MAX} value={details} onChange={(e) => setDetails(e.target.value)} />
      </div>
      <input ref={trap} className="trap" type="text" name="company" tabIndex={-1} autoComplete="off" aria-hidden="true" />
      <div className="suggest-end">
        <button type="submit" className="btn btn-red" aria-disabled={state === 'sending'}>
          {state === 'sending' ? 'Sending…' : 'Send idea'}
        </button>
        <p id="idea-note" className={error ? 'is-error' : ''} aria-live="polite">
          {error || 'No name or email needed. Please leave out anything personal.'}
        </p>
      </div>
    </form>
  );
}

function Idea({ idea, onVote }) {
  return (
    <li>
      <button
        type="button"
        className="vote"
        aria-pressed={idea.mine}
        aria-label={`Vote for ${idea.title}. ${idea.votes} ${idea.votes === 1 ? 'vote' : 'votes'}`}
        onClick={() => onVote(idea)}
      >
        <svg viewBox="0 0 24 24" aria-hidden="true">
          <path d="M6 14l6-6 6 6" />
        </svg>
        <span key={idea.votes}>{idea.votes}</span>
      </button>
      <div>
        <h3>
          {idea.title}
          {idea.planned && <em>Planned</em>}
        </h3>
        {idea.details && <p>{idea.details}</p>}
      </div>
    </li>
  );
}

function IdeaList() {
  const [ideas, setIdeas] = useState(null);
  const [failed, setFailed] = useState(false);
  const [voteError, setVoteError] = useState('');
  const busy = useRef(new Set());

  const load = async () => {
    setFailed(false);
    try {
      setIdeas(await listIdeas());
    } catch {
      setFailed(true);
    }
  };
  useEffect(() => {
    load();
  }, []);

  const change = (id, patch) => setIdeas((all) => all.map((i) => (i.id === id ? { ...i, ...patch } : i)));

  // The number changes at once, and goes back if the vote doesn't save.
  const vote = async (idea) => {
    if (busy.current.has(idea.id)) return;
    busy.current.add(idea.id);
    setVoteError('');
    const mine = !idea.mine;
    change(idea.id, { mine, votes: idea.votes + (mine ? 1 : -1) });
    try {
      change(idea.id, { votes: await voteIdea(idea.id, mine) });
    } catch {
      change(idea.id, { mine: idea.mine, votes: idea.votes });
      setVoteError('Your vote didn’t save. Please try again.');
    } finally {
      busy.current.delete(idea.id);
    }
  };

  if (failed) {
    return (
      <div className="ideas-empty">
        <p role="alert">The ideas didn’t load.</p>
        <button type="button" className="btn btn-line" onClick={load}>
          Try again
        </button>
      </div>
    );
  }
  if (!ideas) return <p className="ideas-empty">Loading the ideas…</p>;
  if (!ideas.length) return <p className="ideas-empty">Nothing to vote on yet. Yours could be the first.</p>;
  return (
    <>
      <p className="vote-error" aria-live="polite">
        {voteError}
      </p>
      <ul className="ideas">
        {ideas.map((i) => (
          <Idea key={i.id} idea={i} onVote={vote} />
        ))}
      </ul>
    </>
  );
}

export function IdeasPage() {
  useEffect(() => {
    setPageDetails({
      title: 'Ideas - TickPocket',
      description: 'Suggest a feature for TickPocket, and vote for the ones you want.',
      colour: '#F7DAE6',
    });
  }, []);

  return (
    <div className="page">
      <a className="skip" href="#main">
        Skip to the page
      </a>
      <Header />
      <main id="main">
        <PageHead hour="evening" title={<>What should<br />it do?</>}>
          <p>We’re still designing TickPocket, so this is the best time to change our minds.</p>
        </PageHead>
        <div className="page-wrap block ideas-grid">
          <section>
            <h2>Suggest an idea</h2>
            <SuggestForm />
          </section>
          <section>
            <h2>Vote for these</h2>
            <p className="ideas-lead">
              They aren’t in the first version yet. Votes help us choose, but they aren’t a promise.{' '}
              <Link to="/building">See what’s already planned</Link>
            </p>
            <IdeaList />
          </section>
        </div>
      </main>
      <Footer />
    </div>
  );
}
