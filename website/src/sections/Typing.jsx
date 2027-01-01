import { useEffect, useState } from 'react';
import { useInView } from '../hooks/useInView.js';
import { useMotion } from '../hooks/useMotion.jsx';

const PARTS = [
  { text: 'Swim', tone: 'orange', means: 'What it is: Swim' },
  { text: 'every Tuesday', tone: 'purple', means: 'Repeats every Tuesday' },
  { text: '6 to 7pm', tone: 'blue', means: 'On your schedule, 6:00 to 7:00 pm' },
  { text: 'remind me 10 min before', tone: 'pink', means: 'Reminder at 5:50 pm' },
  { text: '#health', tone: 'green', means: 'Label: Health' },
];

const REST = 2; // steps spent showing the whole sentence

export function Typing() {
  const { ref, inView } = useInView();
  const { moving } = useMotion();
  const [step, setStep] = useState(PARTS.length);

  useEffect(() => {
    if (!moving) setStep(PARTS.length);
    if (!moving || !inView) return undefined;
    const timer = setInterval(() => setStep((s) => (s + 1) % (PARTS.length + REST)), 1200);
    return () => clearInterval(timer);
  }, [moving, inView]);

  const all = step >= PARTS.length;
  return (
    <div ref={ref}>
      <p className="sentence">
        {PARTS.map((part, i) => (
          <span key={part.text}>
            <span className={`part tone-${part.tone}${all || i === step ? ' is-on' : ''}`}>{part.text}</span>{' '}
          </span>
        ))}
      </p>
      <p className="means" aria-hidden="true">
        {all ? 'All from one sentence' : PARTS[step].means}
      </p>
      <p className="sr">
        TickPocket reads the day, the time, the reminder and the label from that one sentence.
      </p>
    </div>
  );
}
