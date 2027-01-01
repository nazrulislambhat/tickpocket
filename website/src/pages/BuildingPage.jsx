import { useEffect } from 'react';
import { Link } from 'react-router-dom';
import { Footer } from '../components/Footer.jsx';
import { Header } from '../components/Header.jsx';
import { PageHead } from '../components/PageHead.jsx';
import { setPageDetails } from '../pageDetails.js';
import { AppPictures } from '../sections/AppPictures.jsx';

const FEATURES = [
  { name: 'Just type it', text: '“Swim every Tuesday 6 to 7pm” fills in the day, the time and the repeat.' },
  { name: 'Day, week and month', text: 'What’s next has a red outline. What’s over fades.' },
  { name: 'Long things find a place', text: 'Over 30 minutes? It goes in your next free slot. One tap changes it back.' },
  { name: 'Reminders', text: 'At the start, 5 to 60 minutes before, or your own time. Set more than one.' },
  { name: 'Repeats', text: 'Every day, weekdays, weekly, monthly, or the days you choose.' },
  { name: 'Labels', text: 'Your own names, colours and icons. One label for each thing.' },
  { name: 'Inbox', text: 'Drop a thought in now and choose the day later.' },
  { name: 'Google Calendar', text: 'Events sync both ways. To-dos stay out of it.' },
  { name: 'Works offline', text: 'Everything saves on your device first, then syncs.' },
];

const STEPS = [
  { name: 'Design', text: 'Every screen, in light and dark, before any code.', now: true },
  { name: 'The parts you don’t see', text: 'The rules, the server, sign-in and sync that all the apps share.' },
  { name: 'Web app', text: 'To-dos, the calendar, typing, reminders and repeats.' },
  { name: 'Mac app', text: 'The same, plus the menu bar and adding things from anywhere.' },
  { name: 'Android app', text: 'The same, plus a Home Screen widget.' },
  { name: 'Google Calendar', text: 'Your events, kept the same in both places.' },
  { name: 'iPhone app, then launch', text: 'From then on, new features reach every app on the same day.' },
];

const Check = () => (
  <svg viewBox="0 0 14 14" aria-hidden="true">
    <path d="M2.5 7.5 5.6 10.5 11.5 4" />
  </svg>
);

export function BuildingPage() {
  useEffect(() => {
    setPageDetails({
      title: 'What we’re building - TickPocket',
      description: 'The screens, the features and the order we’re building TickPocket in: web, Mac, Android and iPhone.',
      colour: '#D8E5F4',
    });
  }, []);

  return (
    <div className="page">
      <a className="skip" href="#main">
        Skip to the page
      </a>
      <Header />
      <main id="main">
        <PageHead hour="noon" title="What we’re building">
          <p>
            One app that holds your schedule and your <span className="nb">to-dos</span>, and always keeps them
            apart. Here’s how it looks, what it does, and what comes first.
          </p>
        </PageHead>

        <section className="page-wrap block" aria-label="How it looks">
          <AppPictures />
        </section>

        <section className="page-wrap block">
          <h2>Two kinds of things, two places</h2>
          <div className="kinds">
            <div>
              <div className="kind-show tone-blue is-on">
                <strong>Team meeting</strong>
                <span>10:00 to 11:00 am</span>
              </div>
              <h3>Schedule</h3>
              <p>It has a start and an end. It’s a block on your day, never something to tick. When it’s over, it fades.</p>
            </div>
            <div>
              <div className="kind-show kind-todo">
                <span className="circle is-ticked">
                  <Check />
                </span>
                <strong>Buy milk</strong>
              </div>
              <h3>To-do</h3>
              <p>It’s something to get done. Tick it and it’s gone, so your list only shows what’s left.</p>
            </div>
          </div>
        </section>

        <section className="band-white">
          <div className="page-wrap block">
            <h2>What it will do</h2>
            <dl className="features">
              {FEATURES.map((f) => (
                <div key={f.name}>
                  <dt>{f.name}</dt>
                  <dd>{f.text}</dd>
                </div>
              ))}
            </dl>
          </div>
        </section>

        <section className="band-dusk">
          <div className="page-wrap block steps-wrap">
            <div>
              <h2>The order we’re going in</h2>
              <p>There’s no date yet. We’d rather finish each part well than promise a day and miss it.</p>
            </div>
            <ol className="plan">
              {STEPS.map((s) => (
                <li key={s.name} className={s.now ? 'is-now' : ''}>
                  <i aria-hidden="true" />
                  <span>{s.name}</span>
                  <small>{s.now ? `Doing it now. ${s.text}` : s.text}</small>
                </li>
              ))}
            </ol>
          </div>
        </section>

        <section className="page-wrap block onward-wrap">
          <h2>What did we miss?</h2>
          <p>
            Habits, a focus timer, sharing, files and an AI assistant aren’t in the first version. Vote for the ones
            you want, or tell us something new.
          </p>
          <p className="onward">
            <Link className="btn btn-red" to="/ideas">
              See the ideas
            </Link>
            <Link className="btn btn-line" to="/#remind">
              Remind me when it’s ready
            </Link>
          </p>
        </section>
      </main>
      <Footer />
    </div>
  );
}
