import { useEffect, useRef, useState } from 'react';

const TODOS = ['Buy milk', 'Call the bank', 'Book train tickets', 'Reply to Sam', 'Water the plants'];

/** The list and its count sit in two columns, so the page holds the state. */
export function useTodos() {
  const [left, setLeft] = useState(TODOS);
  const [leaving, setLeaving] = useState([]);
  const timers = useRef([]);
  useEffect(() => () => timers.current.forEach(clearTimeout), []);

  return {
    left,
    leaving,
    done: TODOS.length - left.length,
    tick(name) {
      if (leaving.includes(name)) return;
      setLeaving((l) => [...l, name]);
      timers.current.push(
        setTimeout(() => {
          setLeft((l) => l.filter((n) => n !== name));
          setLeaving((l) => l.filter((n) => n !== name));
        }, 380),
      );
    },
    reset: () => setLeft(TODOS),
  };
}

export function TodoList({ left, leaving, tick, reset }) {
  const box = useRef(null);
  const from = useRef(-1);

  // Keyboard users stay in the list: focus moves to what took the place of the ticked one.
  useEffect(() => {
    if (from.current < 0) return;
    const buttons = box.current.querySelectorAll('button');
    buttons[Math.min(from.current, buttons.length - 1)]?.focus({ preventScroll: true });
    from.current = -1;
  }, [left]);

  return (
    <div className="todos" ref={box}>
      {left.length > 0 ? (
        <ul>
          {left.map((name, i) => (
            <li key={name} className={leaving.includes(name) ? 'is-leaving' : ''}>
              <button
                type="button"
                aria-label={`Tick ${name}`}
                onClick={(e) => {
                  if (e.detail === 0) from.current = i;
                  tick(name);
                }}
              >
                <span className="circle">
                  <svg viewBox="0 0 14 14" aria-hidden="true">
                    <path d="M2.5 7.5 5.6 10.5 11.5 4" />
                  </svg>
                </span>
                {name}
              </button>
            </li>
          ))}
        </ul>
      ) : (
        <div className="all-done">
          <p>All done. Enjoy your afternoon.</p>
          <button
            type="button"
            className="btn btn-line"
            onClick={(e) => {
              if (e.detail === 0) from.current = 0;
              reset();
            }}
          >
            Put them back
          </button>
        </div>
      )}
    </div>
  );
}
