import { useEffect, useRef, useState } from 'react';

/** True while the element is on screen, so nothing runs where nobody is looking. */
export function useInView(options = { threshold: 0.25 }) {
  const ref = useRef(null);
  const [inView, setInView] = useState(false);
  const [seen, setSeen] = useState(false);

  useEffect(() => {
    const io = new IntersectionObserver(([entry]) => {
      setInView(entry.isIntersecting);
      if (entry.isIntersecting) setSeen(true);
    }, options);
    io.observe(ref.current);
    return () => io.disconnect();
    // The options never change after the first render.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return { ref, inView, seen };
}
