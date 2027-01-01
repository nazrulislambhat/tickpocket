import { useState } from 'react';

const LABELS = [
  { name: 'Work', tone: 'blue', event: 'Team meeting', time: '10:00 to 11:00 am', icon: 'M16 20V4a2 2 0 0 0-2-2h-4a2 2 0 0 0-2 2v16M4 6h16a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z' },
  { name: 'Health', tone: 'green', event: 'Gym', time: '6:30 to 7:30 pm', icon: 'M19 14c1.5-1.5 3-3.2 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.8 0-3 .5-4.5 2-1.5-1.5-2.7-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4 3 5.5l7 7zM3.2 12H9.5l.5-1 2 4.5 2-7 1.5 3.5h5.3' },
  { name: 'Family', tone: 'pink', event: 'Dinner with Maya', time: '8:00 to 10:00 pm', icon: 'M3 10a2 2 0 0 1 .7-1.5l7-6a2 2 0 0 1 2.6 0l7 6A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8' },
  { name: 'Study', tone: 'amber', event: 'Spanish class', time: '5:00 to 6:30 pm', icon: 'M12 7v14M3 18a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h5a4 4 0 0 1 4 4 4 4 0 0 1 4-4h5a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-6a3 3 0 0 0-3 3 3 3 0 0 0-3-3z' },
  { name: 'Travel', tone: 'teal', event: 'Flight to Rome', time: '7:20 to 9:45 am', icon: 'M17.8 19.2 16 11l3.5-3.5C21 6 21.5 4 21 3c-1-.5-3 0-4.5 1.5L13 8 4.8 6.2c-.5-.1-.9.1-1.1.5l-.3.5c-.2.5-.1 1 .3 1.3L9 12l-2 3H4l-1 1 3 2 2 3 1-1v-3l3-2 3.5 5.3c.3.4.8.5 1.3.3l.5-.2c.4-.3.6-.7.5-1.2z' },
];

const Icon = ({ d }) => (
  <svg className="icon" viewBox="0 0 24 24" aria-hidden="true">
    <path d={d} />
  </svg>
);

export function Labels() {
  const [picked, setPicked] = useState(1);
  const label = LABELS[picked];
  return (
    <div>
      <div className={`sample tone-${label.tone} is-on`}>
        <span className="sample-in" key={label.name}>
          <strong>
            <Icon d={label.icon} />
            {label.event}
          </strong>
          <span>{label.time}</span>
        </span>
      </div>
      <div className="pills pills-tone" role="group" aria-label="Try a label">
        {LABELS.map((l, i) => (
          <button
            type="button"
            key={l.name}
            className={`tone-${l.tone} is-on`}
            aria-pressed={i === picked}
            onClick={() => setPicked(i)}
          >
            <Icon d={l.icon} />
            {l.name}
          </button>
        ))}
      </div>
    </div>
  );
}
