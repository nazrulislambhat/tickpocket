import { useInView } from '../hooks/useInView.js';

/** One hour of the day: the time, what it shows, and something to look at or try. */
export function Section({ time, tone, title, children, aside, id }) {
  const { ref, seen } = useInView({ threshold: 0.15 });
  return (
    <section ref={ref} id={id} className={`hour hour-${tone}${seen ? ' is-seen' : ''}`}>
      <div className="hour-in">
        <p className="time">{time}</p>
        <div className="hour-copy">
          <h2>{title}</h2>
          {children}
        </div>
        {aside && <div className="hour-aside">{aside}</div>}
      </div>
    </section>
  );
}
