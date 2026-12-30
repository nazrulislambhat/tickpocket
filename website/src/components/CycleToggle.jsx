import { useState } from 'react';
import { Reveal } from './Reveal.jsx';

export function CycleToggle() {
  const [mode, setMode] = useState('before');
  const isAfter = mode === 'after';

  return (
    <div className="cycle-grid">
      <Reveal className="cycle-copy">
        <h2>Know which bill a charge lands on</h2>
        <p>
          Set a card’s close day and due day once. Renewals before the close hit the next bill;
          renewals after roll automatically to the following month.
        </p>
        <div className="cycle-toggle" role="group" aria-label="Compare renewal date">
          <button
            type="button"
            className={`cyc-tab${!isAfter ? ' is-on' : ''}`}
            aria-pressed={!isAfter}
            onClick={() => setMode('before')}
          >
            Renews 8 Mar
          </button>
          <button
            type="button"
            className={`cyc-tab${isAfter ? ' is-on' : ''}`}
            aria-pressed={isAfter}
            onClick={() => setMode('after')}
          >
            Renews 25 Mar
          </button>
        </div>
        <p className="cycle-note">
          {isAfter ? (
            <>
              After the 20 Mar close — Cloud backup (₹250) automatically rolls into the{' '}
              <strong>5 May</strong> bill.
            </>
          ) : (
            <>
              Before the 20 Mar close — Gym (₹1,499) is included in the <strong>5 Apr</strong> bill,
              with a reminder 3 days early.
            </>
          )}
        </p>
      </Reveal>

      <Reveal className="cycle-stage" data-mode={mode}>
        <div className="timeline-head">
          <span>Blue card window</span>
          <strong>{isAfter ? '5 May bill' : '5 Apr bill'}</strong>
        </div>
        <div className="cycle-rail" aria-hidden="true">
          <div className="rail-seg rail-open" />
          <div className="rail-seg rail-next" />
          <div className="rail-pin" />
        </div>
        <div className="cycle-dates">
          <div>
            <b>21 Feb</b>
            <span>Window opens</span>
          </div>
          <div className="is-close">
            <b>20 Mar</b>
            <span>Statement closes</span>
          </div>
          <div>
            <b>5 Apr</b>
            <span>Bill due</span>
          </div>
          <div>
            <b>5 May</b>
            <span>Next bill</span>
          </div>
        </div>
        <div className="cycle-result">
          <div>
            <strong>{isAfter ? 'Cloud backup · ₹250' : 'Gym · ₹1,499'}</strong>
            <span>
              {isAfter ? '25 Mar charge · rolls into next cycle' : '8 Mar charge · inside open cycle'}
            </span>
          </div>
          <b>{isAfter ? 'Due 5 May' : 'Due 5 Apr'}</b>
        </div>
      </Reveal>
    </div>
  );
}
