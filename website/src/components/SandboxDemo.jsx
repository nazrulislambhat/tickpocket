import { useEffect, useRef, useState } from 'react';
import { usePrefersReducedMotion } from './Reveal.jsx';

const CARD_RENEWALS = [
  { id: 'gym', name: 'Gym membership', meta: '8 Mar · on 5 Apr bill', amount: '₹1,499', active: true },
  { id: 'music', name: 'Music & video', meta: '12 Mar · on 5 Apr bill', amount: '₹649' },
  { id: 'backup', name: 'Cloud backup', meta: '25 Mar · rolls to 5 May bill', amount: '₹250' },
];

export function SandboxDemo() {
  const [state, setState] = useState('ask');
  const [filled, setFilled] = useState(false);
  const [offset, setOffset] = useState({ phone: 0, sheet: 0 });
  const sandboxRef = useRef(null);
  const reduced = usePrefersReducedMotion();

  useEffect(() => {
    const id = requestAnimationFrame(() => setFilled(true));
    return () => cancelAnimationFrame(id);
  }, []);

  useEffect(() => {
    if (reduced) {
      setOffset({ phone: 0, sheet: 0 });
      return;
    }
    let ticking = false;
    const onScroll = () => {
      if (ticking) return;
      ticking = true;
      requestAnimationFrame(() => {
        const el = sandboxRef.current;
        if (!el || window.innerWidth < 720) {
          setOffset({ phone: 0, sheet: 0 });
          ticking = false;
          return;
        }
        const rect = el.getBoundingClientRect();
        const progress = Math.max(
          -1,
          Math.min(1, (rect.top + rect.height * 0.5 - window.innerHeight * 0.5) / window.innerHeight),
        );
        setOffset({
          phone: Number((progress * -16).toFixed(1)),
          sheet: Number((progress * 10).toFixed(1)),
        });
        ticking = false;
      });
    };
    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onScroll, { passive: true });
    onScroll();
    return () => {
      window.removeEventListener('scroll', onScroll);
      window.removeEventListener('resize', onScroll);
    };
  }, [reduced]);

  return (
    <div className="sandbox enter" style={{ '--d': 2 }} ref={sandboxRef}>
      <div
        className="phone-card"
        data-state={state}
        aria-live="polite"
        style={offset.phone ? { transform: `translate3d(0, ${offset.phone}px, 0)` } : undefined}
      >
        {state === 'ask' && (
          <div className="ph-view">
            <div className="ph-day">2</div>
            <p className="ph-txt">days until Gym takes ₹1,499</p>
            <p className="ph-meta">On Blue card · 5 Apr bill</p>
            <div className="ph-actions">
              <button
                type="button"
                className="ph-btn ph-btn-ghost"
                onClick={() => setState('cancelled')}
              >
                Cancel
              </button>
              <button
                type="button"
                className="ph-btn ph-btn-solid"
                onClick={() => setState('kept')}
              >
                Keep
              </button>
            </div>
          </div>
        )}

        {state === 'kept' && (
          <div className="ph-view">
            <svg className="ph-check" viewBox="0 0 52 52" aria-hidden="true">
              <path d="M12 27l9 9 19-20" pathLength="1" />
            </svg>
            <p className="ph-txt">Keeping Gym.</p>
            <p className="ph-meta">₹1,499 stays on Blue card · 5 Apr bill.</p>
            <button type="button" className="ph-reset" onClick={() => setState('ask')}>
              Try again
            </button>
          </div>
        )}

        {state === 'cancelled' && (
          <div className="ph-view">
            <div className="ph-saved">₹17,988</div>
            <p className="ph-txt">a year stays with you.</p>
            <p className="ph-meta">Drafted cancel note ready to send before 8 Mar.</p>
            <button type="button" className="ph-reset" onClick={() => setState('ask')}>
              Try again
            </button>
          </div>
        )}
      </div>

      <div
        className="sheet"
        style={offset.sheet ? { transform: `translate3d(0, ${offset.sheet}px, 0)` } : undefined}
      >
        <div className="sh-head">
          <strong>Blue card</strong>
          <span className="sh-chip">21 Feb – 20 Mar</span>
        </div>
        <div className="mini-cc">
          <div className="mini-cc-top">
            <div>
              <div className="cc-name">Blue card</div>
              <div className="cc-sub">Closes 20th · Due 5 Apr</div>
            </div>
            <div className="cc-chip" aria-hidden="true" />
          </div>
          <div className="mini-cc-bottom">
            <span className="cc-amt">₹10,450</span>
            <span className="cc-day">Day 12 / 28</span>
          </div>
          <div className="cc-progress" aria-hidden="true">
            <i className={filled ? 'is-filled' : undefined} />
          </div>
        </div>
        <ul className="cc-list">
          {CARD_RENEWALS.map((row) => (
            <li key={row.id} className={`cc-line${row.active ? ' is-active' : ''}`}>
              <div>
                <strong>{row.name}</strong>
                <span>{row.meta}</span>
              </div>
              <b>{row.amount}</b>
            </li>
          ))}
        </ul>
      </div>
    </div>
  );
}
