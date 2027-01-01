import { useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { Footer } from '../components/Footer.jsx';
import { useInView } from '../hooks/useInView.js';
import { joinLaunchList, looksLikeEmail, SITE_URL } from '../lib.js';

function RemindForm() {
  const [email, setEmail] = useState('');
  const [state, setState] = useState('idle');
  const [error, setError] = useState('');
  const input = useRef(null);
  const trap = useRef(null);

  const submit = async (e) => {
    e.preventDefault();
    if (state === 'sending') return;
    if (!looksLikeEmail(email)) {
      setError('Please type your full email address, like sam@example.com.');
      input.current.focus();
      return;
    }
    setError('');
    setState('sending');
    try {
      // People never see this field. Only bots fill it in.
      if (!trap.current.value) await joinLaunchList(email);
      setState('joined');
    } catch {
      setState('idle');
      setError('That didn’t save. Check your internet and try again.');
    }
  };

  return (
    <div aria-live="polite">
      {state === 'joined' ? (
        <p className="joined">Done. We’ll email you once, on launch day.</p>
      ) : (
        <form className="remind" onSubmit={submit} noValidate>
          <label className="sr" htmlFor="email">
            Your email
          </label>
          <input
            ref={input}
            id="email"
            type="email"
            name="email"
            autoComplete="email"
            inputMode="email"
            maxLength={254}
            placeholder="Your email"
            value={email}
            aria-invalid={error ? true : undefined}
            aria-describedby="email-note"
            onChange={(e) => {
              setEmail(e.target.value);
              setError('');
            }}
          />
          <input ref={trap} className="trap" type="text" name="company" tabIndex={-1} autoComplete="off" aria-hidden="true" />
          <button type="submit" className="btn btn-red" aria-disabled={state === 'sending'}>
            {state === 'sending' ? 'Saving…' : 'Remind me'}
          </button>
          <p id="email-note" className={error ? 'note is-error' : 'note'}>
            {error || (
              <>
                One email on launch day. Nothing else. <Link to="/privacy#list">How we use it</Link>
              </>
            )}
          </p>
        </form>
      )}
    </div>
  );
}

function Invite() {
  const [said, setSaid] = useState('');
  const invite = async () => {
    const message = { title: 'TickPocket', text: 'A schedule and a to-do list in one app. Coming soon.', url: SITE_URL };
    if (navigator.share && window.matchMedia('(pointer: coarse)').matches) {
      try {
        await navigator.share(message);
      } catch {
        // They closed the share sheet.
      }
      return;
    }
    try {
      await navigator.clipboard.writeText(SITE_URL);
      setSaid('Link copied');
    } catch {
      setSaid('tickpocket.com');
    }
    setTimeout(() => setSaid(''), 2600);
  };
  return (
    <button type="button" className="invite" onClick={invite}>
      <span aria-live="polite">{said || 'Invite a friend'}</span>
    </button>
  );
}

export function Night() {
  const { ref, seen } = useInView({ threshold: 0.2 });
  return (
    <div ref={ref} className={`night${seen ? ' is-seen' : ''}`}>
      <section id="remind" className="night-in">
        <svg className="moon" viewBox="0 0 24 24" aria-hidden="true">
          <path d="M21 13.2A9.3 9.3 0 1 1 10.8 3a7.3 7.3 0 0 0 10.2 10.2z" />
        </svg>
        <p className="time">10:00 pm</p>
        <h2>
          Sleep well.
          <br />
          We’ll remind you.
        </h2>
        <RemindForm />
        <Invite />
      </section>
      <Footer motion />
    </div>
  );
}
