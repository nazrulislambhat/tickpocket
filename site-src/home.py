#!/usr/bin/env python3
"""Writes the homepage, site/index.html, in the Warm Crisp Editorial layout.
Run `python3 site-src/home.py` after changing the words here, then
`python3 site-src/pages.py`, which stamps the CSS/JS files for browsers."""
import pathlib

ROOT = pathlib.Path(__file__).parent.parent

MARK_SYMBOL = (
    '<symbol id="mark" viewBox="8 4 84 92">'
    '<path class="pocket" fill="#C5161D" d="M12.00,37.00C12.00,34.24 14.24,32.00 17.00,32.00L61.05,32.00L39.81,61.18L31.57,52.93Q29.88,51.25 27.50,51.25Q25.12,51.25 23.43,52.93Q21.75,54.62 21.75,57.00Q21.75,59.38 23.43,61.07L36.43,74.07Q38.12,75.75 40.50,75.75Q42.88,75.75 44.57,74.07Q44.88,73.75 45.15,73.38L74.34,33.28C75.36,34.20 76.00,35.52 76.00,37.00L76.00,70.88C76.00,74.05 74.33,76.99 71.59,78.62L48.59,92.27C45.76,93.95 42.24,93.95 39.41,92.27L16.41,78.62C13.67,76.99 12.00,74.05 12.00,70.88Z"/>'
    '<path class="tick" fill="#17181C" d="M75.28,32.00L61.05,32.00L77.35,9.62Q78.75,7.69 81.11,7.32Q83.46,6.95 85.38,8.35Q87.31,9.75 87.68,12.11Q88.05,14.46 86.65,16.38L75.28,32.00Z"/>'
    '</symbol>'
)

APK_URL = 'https://github.com/nazrulislambhat/tickpocket/releases/latest/download/tickpocket.apk'
WEB_URL = 'https://app.tickpocket.com'


def card_mockup(theme: str, gold_chip: bool = False, extra_cls: str = '') -> str:
    chip = 'cc-chip gold' if gold_chip else 'cc-chip'
    cls = f'cc {theme} {extra_cls}'.strip()
    return (
        f'<div class="{cls}" aria-hidden="true">'
        f'<div class="cc-pill"></div>'
        f'<div class="{chip}"></div>'
        '<div class="cc-discs"><i></i><i></i></div>'
        '</div>'
    )


def calendar_cells() -> str:
    marks = {2: 'mark', 7: 'mark red', 10: 'mark', 18: 'mark', 22: 'mark red', 24: 'mark', 31: 'end'}
    out = []
    for day in range(1, 32):
        cls = f'cal-cell {marks[day]}' if day in marks else 'cal-cell'
        out.append(f'<div class="{cls}">{day}</div>')
    return ''.join(out)


html = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>TickPocket — Know your month before it ends</title>
<meta name="description" content="TickPocket keeps your bills, subscriptions, and credit cards in one calm budget — with a weekly Sunday card check and a clear summary on the last working day of the month.">
<meta name="theme-color" content="#FCFAF6">
<meta name="color-scheme" content="light">
<link rel="canonical" href="https://tickpocket.com/">
<meta property="og:url" content="https://tickpocket.com/">
<meta property="og:type" content="website">
<meta property="og:title" content="TickPocket — Know your month before it ends">
<meta property="og:description" content="Bills, subscriptions, and credit cards in one calm budget. Weekly Sunday card check and last-working-day summary.">
<meta property="og:image" content="https://tickpocket.com/img/link-preview-2.jpg">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="/favicon.ico" sizes="32x32">
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="preload" href="/fonts/instrument-sans-600.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/home.css">
</head>
<body>
<svg width="0" height="0" style="position:absolute" aria-hidden="true">{MARK_SYMBOL}</svg>
<a class="skip" href="#main">Skip to content</a>

<header class="site-head">
  <div class="wrap">
    <nav class="top" aria-label="Primary">
      <a class="brand" href="/"><svg aria-hidden="true"><use href="#mark"/></svg>TickPocket</a>
      <div class="nav-links">
        <a href="#rhythm">Monthly rhythm</a>
        <a href="#cards">Cards</a>
        <a href="#desktop">Desktop</a>
        <a href="/privacy">Privacy</a>
      </div>
      <a class="nav-cta" href="{WEB_URL}">Open web app</a>
    </nav>
  </div>
</header>

<main id="main">
  <section class="wrap hero">
    <div>
      <h1>Know your month <span>before</span> it ends.</h1>
      <p class="lead">TickPocket keeps your bills, subscriptions, and credit cards in one calm budget — with a Sunday card check and a clear summary on the last working day of the month.</p>
      <div class="actions">
        <a class="btn btn-red" href="{APK_URL}">Download for Android</a>
        <a class="btn btn-quiet" href="{WEB_URL}">Open web app</a>
      </div>
      <p class="meta">No bank logins. Works offline on Android. Optional sync on app.tickpocket.com.</p>
    </div>
    <div class="hero-art" aria-label="Sample March budget preview showing ₹40,400 total across bills and credit cards">
      {card_mockup('cc-navy', gold_chip=False, extra_cls='hero-card-back1')}
      {card_mockup('cc-emerald', gold_chip=True, extra_cls='hero-card-back2')}
      <div class="budget-sheet">
        <div class="bs-head"><small>March budget</small><strong>+₹600 over plan</strong></div>
        <div class="bs-total">₹40,400</div>
        <div class="bs-sub">Total due across bills and 2 cards</div>
        <div class="bs-bar" aria-hidden="true"><div class="seg1"></div><div class="seg2"></div><div class="seg3"></div></div>
        <div class="bs-row"><span>Bills &amp; rent</span><b>₹22,000</b></div>
        <div class="bs-row"><span>Blue card</span><b class="over">₹14,600</b></div>
        <div class="bs-row"><span>Green card</span><b>₹3,800</b></div>
      </div>
    </div>
  </section>

  <section class="section" id="rhythm">
    <div class="wrap">
      <div class="section-head">
        <h2>One month, three calm check-ins</h2>
        <p>Instead of noisy charts and bank feeds, TickPocket checks in at the three moments that actually keep a budget honest.</p>
      </div>
      <div class="rhythm">
        <article class="step">
          <div class="step-when">Before each bill</div>
          <h3>Keep, cancel, or pay</h3>
          <p>Every renewal asks while you can still say no. Drop a subscription and get the cancel message written for you.</p>
          <div class="mini" aria-hidden="true">
            <div class="mini-title"><span>Gym renewal</span><span>3 days</span></div>
            <div class="mini-sub">₹1,499/mo · ₹17,988 a year</div>
            <div class="mini-actions"><div class="mini-btn">Cancel</div><div class="mini-btn pri">Keep</div></div>
          </div>
        </article>
        <article class="step">
          <div class="step-when">Every Sunday</div>
          <h3>Check every card</h3>
          <p>Enter each card’s total for the month so far. TickPocket compares it with your plan and flags drift early.</p>
          <div class="mini" aria-hidden="true">
            <div class="mini-title"><span>Blue card</span><span class="delta-red">+₹600 over</span></div>
            <div class="mini-sub">Planned ₹14,000 · Now ₹14,600</div>
            <div class="mini-title mini-sep"><span>Green card</span><span class="delta-ok">As planned</span></div>
          </div>
        </article>
        <article class="step">
          <div class="step-when">Last working day</div>
          <h3>Month-end wrap-up</h3>
          <p>Before the month closes, one summary adds up every bill and every card — so payday planning has zero surprises.</p>
          <div class="mini" aria-hidden="true">
            <div class="mini-title"><span>March summary</span><span>₹40,400</span></div>
            <div class="mini-sub-row"><span>Bills &amp; subscriptions</span><span>₹22,000</span></div>
            <div class="mini-sub-row"><span>All credit cards</span><span>₹18,400</span></div>
          </div>
        </article>
      </div>
    </div>
  </section>

  <section class="section" id="cards">
    <div class="wrap cards-split">
      <div>
        <h2>Your cards, cleanly pictured</h2>
        <p>Type a card’s name and TickPocket gives it a crisp stylized look inspired by over 100 popular Indian credit cards — or choose your own icon or colour.</p>
        <ul class="plain-list">
          <li>Never asks for card numbers or CVV</li>
          <li>No expiry dates or bank logins</li>
          <li>Only the name, icon, and weekly totals you enter</li>
        </ul>
      </div>
      <div class="card-row">
        {card_mockup('cc-navy', gold_chip=False)}
        {card_mockup('cc-emerald', gold_chip=True)}
        {card_mockup('cc-obsidian', gold_chip=True)}
        {card_mockup('cc-burgundy', gold_chip=False)}
      </div>
    </div>
  </section>

  <section class="desk-band" id="desktop">
    <div class="wrap desk-grid">
      <div>
        <h2>Also on your desk</h2>
        <p>Open app.tickpocket.com on a laptop for a calm monthly wall calendar, a clean table of everything recurring, and a side-by-side Cards panel — synced with your phone when you sign in.</p>
      </div>
      <div class="browser" aria-hidden="true">
        <div class="browser-top">
          <div class="browser-dots"><i></i><i></i><i></i></div>
          <span>app.tickpocket.com</span>
          <span>March</span>
        </div>
        <div class="browser-body">
          <div class="cal-grid">{calendar_cells()}</div>
          <div class="cal-side">
            <h4>This month</h4>
            <div class="item"><span>Bills</span><strong>₹22,000</strong></div>
            <div class="item"><span>Blue card</span><strong class="over">₹14,600</strong></div>
            <div class="item"><span>Green card</span><strong>₹3,800</strong></div>
            <div class="item total"><span>Total</span><strong>₹40,400</strong></div>
          </div>
        </div>
      </div>
    </div>
  </section>

  <section class="wrap cta">
    <h2>Start next month with one clear number.</h2>
    <p>Free to test today on Android and the web. Coming soon to Play Store and iPhone.</p>
    <div class="actions">
      <a class="btn btn-red" href="{APK_URL}">Download Android APK</a>
      <a class="btn btn-quiet" href="{WEB_URL}">Open web app</a>
    </div>
  </section>
</main>

<footer class="site-foot">
  <div class="wrap foot-row">
    <span>A <a class="stack" href="https://stacknothing.com">StackNothing</a> product</span>
    <nav aria-label="Help and policies">
      <a href="{WEB_URL}">Web app</a>
      <a href="/privacy">Privacy</a>
      <a href="/terms">Terms</a>
      <a href="/delete-account">Delete account</a>
      <a href="/support">Support</a>
    </nav>
  </div>
</footer>
</body>
</html>
'''

(ROOT / 'site/index.html').write_text(html)
