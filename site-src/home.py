#!/usr/bin/env python3
"""Writes the homepage, site/index.html: a month on one line.
Run `python3 site-src/home.py` after changing the words here, then
`python3 site-src/pages.py`, which stamps the CSS files for browsers."""
import json
import pathlib

ROOT = pathlib.Path(__file__).parent.parent
ICONS = json.loads((ROOT / 'assets/icons/things.json').read_text())['paths']

APK_URL = 'https://github.com/nazrulislambhat/tickpocket/releases/latest/download/tickpocket.apk'
WEB_URL = 'https://app.tickpocket.com'

# The day, what it is, its icon, what it costs, and how big the icon is on a wide
# screen: roughly, the more it costs, the bigger.
MARCH = [
    (1, 'Rent', 'house-line', 18000, 156),
    (5, 'Electricity', 'lightning', 1200, 100),
    (8, 'Gym', 'barbell', 1499, 112),
    (12, 'Broadband', 'bold:wifi-high', 999, 98),
    (15, 'Car loan', 'car', 9500, 140),
    (19, 'Music', 'music-note', 119, 76),
    (22, 'Phone', 'device-mobile', 399, 88),
]


def rupees(n: int) -> str:
    """₹1,18,000, grouped the Indian way."""
    s = str(n)
    head, tail = s[:-3], s[-3:]
    while len(head) > 2:
        tail, head = head[-2:] + ',' + tail, head[:-2]
    return '₹' + (head + ',' + tail if head else tail)


def icon(name: str) -> str:
    return f'<svg class="ic" viewBox="0 0 256 256" aria-hidden="true"><path d="{ICONS[name]}"/></svg>'


MARK = '<svg class="mark" aria-hidden="true"><use href="#mark"/></svg>'

line = '\n'.join(
    f'        <li style="--day:{day};--size:{size}"{" class=ask" if name == "Gym" else ""}>'
    f'<span class="day">{day}</span><i class="dot"></i>{icon(art)}'
    f'<span class="name">{name}</span> <span class="price">{rupees(price)}</span></li>'
    for day, name, art, price, size in MARCH)
total = rupees(sum(x[3] for x in MARCH))


def question(label: str, art: str, words: str, no: str, yes: str) -> str:
    return f'''<div class="phone" role="img" aria-label="{label}">
          {MARK}
          <div class="big">{icon(art)}</div>
          <p class="count"><b>2</b><span>{words}</span></p>
          <p class="answers"><span>{no}</span><span>{yes}</span></p>
        </div>'''


due = ''.join(
    f'<li{" class=over" if over else ""}>{icon(art)}<span>{name}</span><b>{rupees(price)}</b></li>'
    for art, name, price, over in [
        ('credit-card', 'Blue card', 4216, True),
        ('house-line', 'Rent', 18000, False),
        ('car', 'Car loan', 9500, False),
        ('lightning', 'Electricity', 1200, False),
    ])
summary = f'''<div class="phone paper" role="img" aria-label="The app: ₹32,916 due in March, with each payment below.">
          {MARK}
          <div class="due"><b>₹32,916</b><span>due in March</span></div>
          <ul>{due}</ul>
        </div>'''

html = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>TickPocket: see the whole month before it starts</title>
<meta name="description" content="Every bill, loan and subscription on the day it’s due, with a reminder before each one. Free, with no account needed to begin.">
<meta name="theme-color" content="#17181C">
<meta name="color-scheme" content="light">
<link rel="canonical" href="https://tickpocket.com/">
<meta property="og:url" content="https://tickpocket.com/">
<meta property="og:type" content="website">
<meta property="og:title" content="See the whole month before it starts">
<meta property="og:description" content="Every bill, loan and subscription on the day it’s due, with a reminder before each one.">
<meta property="og:image" content="https://tickpocket.com/img/link-preview-3.jpg">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="Seven payments in March on one line, {total} in all.">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="/favicon.ico" sizes="32x32">
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="preload" href="/fonts/instrument-sans-600.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/home.css">
</head>
<body>
<svg width="0" height="0" class="defs" aria-hidden="true"><symbol id="mark" viewBox="0 0 100 100"><g transform="translate(4 -5)"><path d="M12.00,37.00C12.00,34.24 14.24,32.00 17.00,32.00L61.05,32.00L39.81,61.18L31.57,52.93Q29.88,51.25 27.50,51.25Q25.12,51.25 23.43,52.93Q21.75,54.62 21.75,57.00Q21.75,59.38 23.43,61.07L36.43,74.07Q38.12,75.75 40.50,75.75Q42.88,75.75 44.57,74.07Q44.88,73.75 45.15,73.38L74.34,33.28C75.36,34.20 76.00,35.52 76.00,37.00L76.00,70.88C76.00,74.05 74.33,76.99 71.59,78.62L48.59,92.27C45.76,93.95 42.24,93.95 39.41,92.27L16.41,78.62C13.67,76.99 12.00,74.05 12.00,70.88Z"/><path d="M75.28,32.00L61.05,32.00L77.35,9.62Q78.75,7.69 81.11,7.32Q83.46,6.95 85.38,8.35Q87.31,9.75 87.68,12.11Q88.05,14.46 86.65,16.38L75.28,32.00Z"/></g></symbol></svg>
<a class="skip" href="#main">Skip to the page</a>
<div class="night">
  <header class="wrap top">
    <a class="brand" href="/" aria-label="TickPocket home">{MARK}TickPocket</a>
    <a class="start" href="{WEB_URL}">Start free</a>
  </header>
  <main id="main" class="wrap hero">
    <div class="say">
      <h1>See the whole month before it starts.</h1>
      <div>
        <p>Every bill, loan and subscription on the day it’s due. We remind you before each one.</p>
        <a class="go" href="{WEB_URL}">Add my month</a>
        <p class="small">Free. No account needed.</p>
      </div>
    </div>
    <div class="march">
      <ol aria-label="A sample March">
{line}
      </ol>
    </div>
    <p class="total"><span>All of March</span> <b>{total}</b></p>
  </main>
</div>

<section class="wrap moments" aria-label="How it helps">
  <article>
    <div>
      <h2>Before each payment</h2>
      <p>Two days before the gym takes ₹1,499, your phone asks if you still go. Keep it, or cancel it with a message we write for you.</p>
    </div>
    {question('The app: 2 days until Gym takes ₹1,499. Cancel or Keep.', 'barbell', 'days until Gym<br>takes ₹1,499', 'Cancel', 'Keep')}
  </article>
  <article>
    <div>
      <h2>Every Sunday</h2>
      <p>Type what’s on each card. If one is heading over your plan, you’ll see it while there’s time.</p>
    </div>
    {question('The app: 2 cards to check this Sunday. Later or Start.', 'credit-card', 'cards to check<br>this Sunday', 'Later', 'Start')}
  </article>
  <article>
    <div>
      <h2>At the end</h2>
      <p>One number for the month, and what made it more or less than you planned.</p>
    </div>
    {summary}
  </article>
</section>

<section class="promises" aria-label="What we never ask for">
  <div class="wrap">
    <div><h3>No bank login</h3><p>You type what you pay for. Nothing is read from your accounts.</p></div>
    <div><h3>No card numbers</h3><p>A card is only a name, like “Blue card”.</p></div>
    <div><h3>No account to begin</h3><p>Add one later, to see the same list on your phone and computer.</p></div>
  </div>
</section>

<section class="end">
  <div class="wrap">
    <h2>Put March on one line.</h2>
    <div>
      <a class="go" href="{WEB_URL}">Add my month</a>
      <p>Reminders come from the <a href="{APK_URL}">Android app</a>. iPhone is on its way.</p>
    </div>
  </div>
</section>

<footer class="wrap foot">
  <span>A <a href="https://stacknothing.com">StackNothing</a> product</span>
  <nav aria-label="Help and policies">
    <a href="/privacy">Privacy</a>
    <a href="/terms">Terms</a>
    <a href="/support">Support</a>
    <a href="/delete-account">Delete account</a>
  </nav>
</footer>
</body>
</html>
'''

(ROOT / 'site/index.html').write_text(html)
