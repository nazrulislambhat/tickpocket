import { createContext, useContext, useEffect, useMemo, useState } from 'react';

const MotionContext = createContext({ moving: true, paused: false, toggle: () => {} });

const QUERY = '(prefers-reduced-motion: reduce)';

/** Movement stops when the system asks for less of it, or from the footer button. */
export function MotionProvider({ children }) {
  const [reduced, setReduced] = useState(() => window.matchMedia(QUERY).matches);
  const [paused, setPaused] = useState(false);

  useEffect(() => {
    const mq = window.matchMedia(QUERY);
    const onChange = (e) => setReduced(e.matches);
    mq.addEventListener('change', onChange);
    return () => mq.removeEventListener('change', onChange);
  }, []);

  useEffect(() => {
    document.documentElement.classList.toggle('is-still', paused);
  }, [paused]);

  const value = useMemo(
    () => ({ moving: !reduced && !paused, reduced, paused, toggle: () => setPaused((p) => !p) }),
    [reduced, paused],
  );
  return <MotionContext.Provider value={value}>{children}</MotionContext.Provider>;
}

export const useMotion = () => useContext(MotionContext);
