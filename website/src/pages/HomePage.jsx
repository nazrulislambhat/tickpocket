import { useEffect } from 'react';
import { Link } from 'react-router-dom';
import { Header } from '../components/Header.jsx';
import { DayView } from '../sections/DayView.jsx';
import { Labels } from '../sections/Labels.jsx';
import { Night } from '../sections/Night.jsx';
import { Plan } from '../sections/Plan.jsx';
import { Reminder } from '../sections/Reminder.jsx';
import { Section } from '../sections/Section.jsx';
import { TodoList, useTodos } from '../sections/TodoList.jsx';
import { Typing } from '../sections/Typing.jsx';
import { setPageDetails } from '../pageDetails.js';

export function HomePage() {
  const todos = useTodos();

  useEffect(() => {
    setPageDetails({
      title: 'TickPocket: your schedule and your to-dos in one app',
      description:
        'A schedule for things with a time, and a list for things to get done. One app that never mixes them up. Coming soon to web, Mac, Android and iPhone.',
      colour: '#F8E4B8',
    });
  }, []);

  return (
    <>
      <a className="skip" href="#main">
        Skip to the page
      </a>
      <Header clock />
      <main id="main">
        <section className="morning">
          <div className="sun" aria-hidden="true" />
          <div className="morning-in">
            <p className="time">7:00 am</p>
            <h1>
              Good morning.
              <br />
              Here’s your day.
            </h1>
            <p className="lead">
              TickPocket keeps your schedule and your <span className="nb">to-dos</span> in one app, and never
              mixes them up. Coming soon. Scroll to see a day with it.
            </p>
          </div>
        </section>

        <Section time="8:00 am" tone="cream" title="Write it the way you’d say it">
          <Typing />
        </Section>

        <Section time="10:00 am" tone="blue" title="Your time has a place" aside={<DayView />}>
          <p>
            See your day, week or month. Anything longer than 30 minutes goes on your schedule by itself.
            Google Calendar syncs both ways.
          </p>
        </Section>

        <Section time="1:00 pm" tone="white" title="Tick it and it’s gone" aside={<TodoList {...todos} />}>
          <p>Small things don’t belong on a calendar. They wait in a list, and leave when they’re done. Try it.</p>
          <p className="count" aria-live="polite">
            {todos.done ? `${todos.done} done today` : 'Nothing done yet'}
          </p>
        </Section>

        <Section time="4:15 pm" tone="pink" title="A nudge before you’re late" aside={<Reminder />}>
          <p>Choose one of these or set your own time. Reminders work even without internet.</p>
        </Section>

        <Section time="6:30 pm" tone="red" title="Colour tells you what it’s for" aside={<Labels />}>
          <p>
            Make your own labels with a colour and an icon. One label for each thing, so your week stays easy to
            read.
          </p>
        </Section>

        <Section time="8:30 pm" tone="dusk" title="Our own list for tomorrow" aside={<Plan />}>
          <p>
            We’re designing TickPocket now, then building it one app at a time. We’ll share a date once we’re sure
            of it.
          </p>
          <p>Every app will sync, work offline, and have a light and a dark mode.</p>
          <p className="onward">
            <Link className="btn btn-line" to="/building">
              See what we’re building
            </Link>
            <Link className="btn btn-line" to="/ideas">
              Suggest an idea
            </Link>
          </p>
        </Section>

        <Night />
      </main>
    </>
  );
}
