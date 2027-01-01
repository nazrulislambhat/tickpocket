const HOURS = ['9 am', '10 am', '11 am', '12 pm', '1 pm'];

export function DayView() {
  return (
    <div
      className="dayview"
      role="img"
      aria-label="A morning on the schedule: a team meeting from 10 to 11, then writing a report from 11 to 1, outlined in red because it is next."
    >
      {HOURS.map((h) => (
        <span className="dayview-hour" key={h}>
          {h}
        </span>
      ))}
      <div className="dayview-block tone-blue is-on" style={{ top: '20.5%', height: '18.6%' }}>
        <strong>Team meeting</strong>
        <span>10:00 to 11:00</span>
      </div>
      <div className="dayview-block tone-amber is-on is-next" style={{ top: '40.5%', height: '38.6%' }}>
        <strong>Write report</strong>
        <span>11:00 to 1:00</span>
      </div>
      <div className="now">
        <i />
      </div>
    </div>
  );
}
