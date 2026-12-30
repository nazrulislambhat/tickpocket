import { useEffect } from 'react';
import { APK_URL, Header, WEB_URL } from '../components/Header.jsx';
import { Footer } from '../components/Footer.jsx';
import { SandboxDemo } from '../components/SandboxDemo.jsx';
import { CycleToggle } from '../components/CycleToggle.jsx';
import { CountUp } from '../components/CountUp.jsx';
import { Reveal } from '../components/Reveal.jsx';
import icons from '../data/icons.json';

function FeatureIcon({ name }) {
  return (
    <svg className="ic" viewBox="0 0 256 256" aria-hidden="true">
      <path d={icons[name]} />
    </svg>
  );
}

const RHYTHM = [
  {
    tone: 'tile-red',
    icon: 'barbell',
    when: '2 days before',
    title: 'Ask before you pay',
    text: 'Your phone asks whether to keep or cancel — naming the card and which bill date the renewal lands on. Cancel comes with a drafted note.',
  },
  {
    tone: 'tile-yellow',
    icon: 'credit-card',
    when: 'Every Sunday',
    title: 'Ten-second card check',
    text: 'Type each card’s current running total once a week. If spend is creeping over your plan, you see it weeks before statement day.',
  },
  {
    tone: 'tile-green',
    icon: 'calendar-check',
    when: 'Last working day',
    title: 'One clean wrap-up',
    text: 'Direct debits, loans, and upcoming card bills added up once before payday — ready inside the app and on Android.',
  },
];

const PROMISES = [
  {
    title: 'No bank login',
    text: 'You enter what you pay for. Nothing reads your accounts or messages.',
  },
  {
    title: 'No card numbers',
    text: 'A card is only a name, a colour, and optional close and due days.',
  },
  {
    title: 'No account to begin',
    text: 'Start immediately. Add an account later to sync Android and web.',
  },
];

export function HomePage() {
  useEffect(() => {
    document.title = 'TickPocket: see the bill, see the card, keep the calm';
    const metaDesc = document.querySelector('meta[name="description"]');
    if (metaDesc) {
      metaDesc.setAttribute(
        'content',
        'One quiet reminder two days before a renewal, tied straight to the credit card cycle it hits — and one clean summary on the last working day.',
      );
    }
    const themeMeta = document.querySelector('meta[name="theme-color"]');
    if (themeMeta) themeMeta.setAttribute('content', '#FFFFFF');
  }, []);

  return (
    <>
      <a className="skip" href="#main">
        Skip to the page
      </a>
      <Header />

      <main id="main">
        <section className="wrap hero">
          <div className="hero-copy">
            <h1 className="enter" style={{ '--d': 0 }}>
              See the bill.
              <br />
              See the card.
              <br />
              Keep the calm.
            </h1>
            <p className="lead enter" style={{ '--d': 1 }}>
              One quiet reminder two days before a renewal, tied straight to the card cycle it hits
              — and one clean summary on the last working day.
            </p>
            <div className="ctas enter" style={{ '--d': 2 }}>
              <a className="btn btn-red" href={WEB_URL}>
                Add my month
              </a>
              <a className="btn btn-soft" href={APK_URL}>
                Android app
              </a>
            </div>
            <dl className="facts enter" style={{ '--d': 3 }}>
              <div>
                <dt>Phone + Web</dt>
                <dd>Same calm blocks on both</dd>
              </div>
              <div>
                <dt>Zero bank logins</dt>
                <dd>Names, colours, and dates only</dd>
              </div>
              <div>
                <dt>Sunday checks</dt>
                <dd>Spot card drift in 10 seconds</dd>
              </div>
              <div>
                <dt>Statement cycles</dt>
                <dd>Know which bill a charge hits</dd>
              </div>
            </dl>
          </div>

          <SandboxDemo />
        </section>

        <section className="wrap summary-wrap" id="summary" aria-label="Last working day summary">
          <Reveal className="wrap-band">
            <div className="wb-copy">
              <h2>Last working day summary</h2>
              <p>Every direct debit, loan, and credit card bill totalled before salary lands.</p>
            </div>
            <div className="wb-stats">
              <div>
                <CountUp target={28700} />
                <span>Direct debits</span>
              </div>
              <div>
                <CountUp target={14600} />
                <span>Card bills</span>
              </div>
              <div>
                <CountUp target={43300} className="is-green" />
                <span>March total</span>
              </div>
            </div>
          </Reveal>
        </section>

        <section className="wrap section" id="how" aria-label="How TickPocket works">
          <Reveal className="sec-head">
            <h2>Three calm beats every month</h2>
            <p>
              Red only speaks when money is about to leave. Everything else stays quiet until you
              want it.
            </p>
          </Reveal>
          <div className="rhythm">
            {RHYTHM.map((card, i) => (
              <Reveal as="article" key={card.title} className={`tile ${card.tone}`} stagger={i}>
                <div className="tile-top">
                  <FeatureIcon name={card.icon} />
                  <span>{card.when}</span>
                </div>
                <div>
                  <h3>{card.title}</h3>
                  <p>{card.text}</p>
                </div>
              </Reveal>
            ))}
          </div>
        </section>

        <section className="wrap section" id="cycles" aria-label="Credit card statement cycles">
          <CycleToggle />
        </section>

        <section className="promises" aria-label="What we never ask for">
          <div className="wrap promises-grid">
            {PROMISES.map((item, i) => (
              <Reveal key={item.title} className="promise" stagger={i}>
                <h3>{item.title}</h3>
                <p>{item.text}</p>
              </Reveal>
            ))}
          </div>
        </section>

        <section className="wrap end-wrap">
          <Reveal className="end-card">
            <div>
              <h2>Put next month in order.</h2>
              <p>Free on the web and Android. iPhone is on its way.</p>
            </div>
            <div className="end-actions">
              <a className="btn btn-white" href={WEB_URL}>
                Add my month
              </a>
              <a className="btn btn-outline-white" href={APK_URL}>
                Android APK
              </a>
            </div>
          </Reveal>
        </section>
      </main>

      <Footer />
    </>
  );
}
