const STEPS = [
  { name: 'Finish the design', note: 'Doing it now', now: true },
  { name: 'Web app', note: 'In any browser' },
  { name: 'Mac app', note: 'What’s next, in the menu bar' },
  { name: 'Android app', note: 'With a Home Screen widget' },
  { name: 'iPhone app', note: 'Then everything, together' },
];

export function Plan() {
  return (
    <ol className="plan">
      {STEPS.map((s) => (
        <li key={s.name} className={s.now ? 'is-now' : ''}>
          <i aria-hidden="true" />
          <span>{s.name}</span>
          <small>{s.note}</small>
        </li>
      ))}
    </ol>
  );
}
