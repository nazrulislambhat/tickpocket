import { useState } from 'react';

const APPS = [
  { id: 'web', name: 'Web', wide: true, note: 'Opens in any browser. This comes first.' },
  { id: 'mac', name: 'Mac', wide: true, note: 'A real Mac app, with what’s next in the menu bar.' },
  { id: 'android', name: 'Android', note: 'Made for Android, with a Home Screen widget.' },
  { id: 'iphone', name: 'iPhone', note: 'The same day, made for iPhone.' },
];

/** The screens as designed, on each device, in light and dark. */
export function AppPictures() {
  const [picked, setPicked] = useState('web');
  const [dark, setDark] = useState(false);
  const app = APPS.find((a) => a.id === picked);
  const mode = dark ? 'dark' : 'light';

  return (
    <div className="apps">
      <div className="apps-bar">
        <div className="pills" role="group" aria-label="Choose a device">
          {APPS.map((a) => (
            <button type="button" key={a.id} aria-pressed={a.id === picked} onClick={() => setPicked(a.id)}>
              {a.name}
            </button>
          ))}
        </div>
        <button type="button" className="btn btn-line" onClick={() => setDark((d) => !d)}>
          {dark ? 'Show light mode' : 'Show dark mode'}
        </button>
      </div>
      <figure>
        <div className="apps-stage">
          <img
            key={`${picked}-${mode}`}
            className={app.wide ? 'is-wide' : 'is-tall'}
            src={`/img/app/${picked}-${mode}.webp`}
            width={app.wide ? 1600 : 640}
            height={app.wide ? 1000 : 1385}
            alt={`The Today screen on ${app.name} in ${mode} mode: the day’s schedule as coloured blocks, and a list of to-dos.`}
          />
        </div>
        <figcaption aria-live="polite">{app.note} This is a design picture, so details may change.</figcaption>
      </figure>
    </div>
  );
}
