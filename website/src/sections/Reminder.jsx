import { useState } from 'react';

// The dentist is at 4:30 pm.
const TIMES = [
  { name: 'At the start', title: 'Dentist now', at: '4:30 pm' },
  { name: '5 min', title: 'Dentist in 5 minutes', at: '4:25 pm' },
  { name: '15 min', title: 'Dentist in 15 minutes', at: '4:15 pm' },
  { name: '30 min', title: 'Dentist in 30 minutes', at: '4:00 pm' },
  { name: '1 hour', title: 'Dentist in 1 hour', at: '3:30 pm' },
];

export function Reminder() {
  const [picked, setPicked] = useState(2);
  return (
    <div className="reminder">
      <div className="notice" key={picked}>
        <svg className="bell" viewBox="0 0 24 24" aria-hidden="true">
          <path d="M6 9a6 6 0 0 1 12 0c0 6 3 7 3 8H3c0-1 3-2 3-8M10.3 21a2 2 0 0 0 3.4 0" />
        </svg>
        <div>
          <strong>{TIMES[picked].title}</strong>
          <span>4:30 to 5:15 pm</span>
        </div>
        <time>{TIMES[picked].at}</time>
      </div>
      <div className="pills" role="group" aria-label="When to remind you">
        {TIMES.map((t, i) => (
          <button type="button" key={t.name} aria-pressed={i === picked} onClick={() => setPicked(i)}>
            {t.name}
          </button>
        ))}
      </div>
    </div>
  );
}
