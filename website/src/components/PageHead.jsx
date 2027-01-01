/** The top of an inside page: a colour, and the sun where it would be at that hour. */
export function PageHead({ hour, title, children }) {
  return (
    <div className={`page-head at-${hour}`}>
      <div className="sun" aria-hidden="true" />
      <div className="page-wrap">
        <h1>{title}</h1>
        {children}
      </div>
    </div>
  );
}
