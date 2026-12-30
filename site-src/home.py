#!/usr/bin/env python3
"""Writes the homepage, site/index.html (Concept 8: Live Sandbox).
Run `python3 site-src/home.py` after changing copy/structure here, then
`python3 site-src/pages.py`, which rebuilds legal pages and stamps assets."""
import json
import pathlib

ROOT = pathlib.Path(__file__).parent.parent
ICONS = json.loads((ROOT / 'assets/icons/things.json').read_text())['paths']

APK_URL = 'https://github.com/nazrulislambhat/tickpocket/releases/latest/download/tickpocket.apk'
WEB_URL = 'https://app.tickpocket.com'

MARK = '<svg class="mark" aria-hidden="true"><use href="#mark"/></svg>'


def icon(name: str) -> str:
    return f'<svg class="ic" viewBox="0 0 256 256" aria-hidden="true"><path d="{ICONS[name]}"/></svg>'


html = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>TickPocket: see the bill, see the card, keep the calm</title>
<meta name="description" content="One quiet reminder two days before a renewal, tied straight to the credit card cycle it hits — and one clean summary on the last working day.">
<meta name="theme-color" content="#FFFFFF">
<meta name="color-scheme" content="light">
<link rel="canonical" href="https://tickpocket.com/">
<meta property="og:url" content="https://tickpocket.com/">
<meta property="og:type" content="website">
<meta property="og:title" content="See the bill. See the card. Keep the calm.">
<meta property="og:description" content="Every bill, loan and card cycle on one calm timeline, with a reminder before each one.">
<meta property="og:image" content="https://tickpocket.com/img/link-preview-3.jpg">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="TickPocket reminder card beside a Blue card statement cycle sheet.">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="/favicon.ico" sizes="32x32">
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="preload" href="/fonts/instrument-sans-600.woff2" as="font" type="font/woff2" crossorigin>
<link rel="preload" href="/fonts/instrument-sans-500.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/home.css">
</head>
<body>
<svg width="0" height="0" class="defs" aria-hidden="true">
  <symbol id="mark" viewBox="8 4 84 92">
    <path fill="#C5161D" d="M12.00,37.00C12.00,34.24 14.24,32.00 17.00,32.00L61.05,32.00L39.81,61.18L31.57,52.93Q29.88,51.25 27.50,51.25Q25.12,51.25 23.43,52.93Q21.75,54.62 21.75,57.00Q21.75,59.38 23.43,61.07L36.43,74.07Q38.12,75.75 40.50,75.75Q42.88,75.75 44.57,74.07Q44.88,73.75 45.15,73.38L74.34,33.28C75.36,34.20 76.00,35.52 76.00,37.00L76.00,70.88C76.00,74.05 74.33,76.99 71.59,78.62L48.59,92.27C45.76,93.95 42.24,93.95 39.41,92.27L16.41,78.62C13.67,76.99 12.00,74.05 12.00,70.88Z"/>
    <path fill="currentColor" d="M75.28,32.00L61.05,32.00L77.35,9.62Q78.75,7.69 81.11,7.32Q83.46,6.95 85.38,8.35Q87.31,9.75 87.68,12.11Q88.05,14.46 86.65,16.38L75.28,32.00Z"/>
  </symbol>
</svg>

<a class="skip" href="#main">Skip to the page</a>

<header class="site-head" id="site-head">
  <div class="wrap nav">
    <a class="brand" href="/" aria-label="TickPocket home">{MARK}TickPocket</a>
    <nav class="nav-links" aria-label="Primary">
      <a href="#how">How it works</a>
      <a href="#cycles">Card cycles</a>
      <a href="#summary">Month-end</a>
      <a href="/privacy">Privacy</a>
    </nav>
    <a class="btn btn-ink btn-sm" href="{WEB_URL}">Open web app</a>
  </div>
  <div class="scroll-rail" aria-hidden="true"><span id="scroll-bar"></span></div>
</header>

<main id="main">
  <section class="wrap hero">
    <div class="hero-copy">
      <h1 class="enter" style="--d:0">See the bill.<br>See the card.<br>Keep the calm.</h1>
      <p class="lead enter" style="--d:1">One quiet reminder two days before a renewal, tied straight to the card cycle it hits — and one clean summary on the last working day.</p>
      <div class="ctas enter" style="--d:2">
        <a class="btn btn-red" href="{WEB_URL}">Add my month</a>
        <a class="btn btn-soft" href="{APK_URL}">Android app</a>
      </div>
      <dl class="facts enter" style="--d:3">
        <div><dt>Phone + Web</dt><dd>Same calm blocks on both</dd></div>
        <div><dt>Zero bank logins</dt><dd>Names, colours, and dates only</dd></div>
        <div><dt>Sunday checks</dt><dd>Spot card drift in 10 seconds</dd></div>
        <div><dt>Statement cycles</dt><dd>Know which bill a charge hits</dd></div>
      </dl>
    </div>

    <div class="sandbox enter" style="--d:2" id="sandbox">
      <div class="phone-card" id="demo-phone" data-state="ask" aria-live="polite">
        <div class="ph-view ph-ask">
          <div class="ph-day">2</div>
          <p class="ph-txt">days until Gym takes ₹1,499</p>
          <p class="ph-meta">On Blue card · 5 Apr bill</p>
          <div class="ph-actions">
            <button type="button" class="ph-btn ph-btn-ghost" data-demo="cancel">Cancel</button>
            <button type="button" class="ph-btn ph-btn-solid" data-demo="keep">Keep</button>
          </div>
        </div>
        <div class="ph-view ph-kept" hidden>
          <svg class="ph-check" viewBox="0 0 52 52" aria-hidden="true">
            <path d="M12 27l9 9 19-20" pathLength="1"/>
          </svg>
          <p class="ph-txt">Keeping Gym.</p>
          <p class="ph-meta">₹1,499 stays on Blue card · 5 Apr bill.</p>
          <button type="button" class="ph-reset" data-demo="reset">Try again</button>
        </div>
        <div class="ph-view ph-cancelled" hidden>
          <div class="ph-saved">₹17,988</div>
          <p class="ph-txt">a year stays with you.</p>
          <p class="ph-meta">Drafted cancel note ready to send before 8 Mar.</p>
          <button type="button" class="ph-reset" data-demo="reset">Try again</button>
        </div>
      </div>

      <div class="sheet" id="demo-sheet">
        <div class="sh-head">
          <strong>Blue card</strong>
          <span class="sh-chip">21 Feb – 20 Mar</span>
        </div>
        <div class="mini-cc">
          <div class="mini-cc-top">
            <div>
              <div class="cc-name">Blue card</div>
              <div class="cc-sub">Closes 20th · Due 5 Apr</div>
            </div>
            <div class="cc-chip" aria-hidden="true"></div>
          </div>
          <div class="mini-cc-bottom">
            <span class="cc-amt">₹10,450</span>
            <span class="cc-day">Day 12 / 28</span>
          </div>
          <div class="cc-progress" aria-hidden="true"><i id="cc-fill"></i></div>
        </div>
        <ul class="cc-list">
          <li class="cc-line is-active" data-item="gym">
            <div><strong>Gym membership</strong><span>8 Mar · on 5 Apr bill</span></div>
            <b>₹1,499</b>
          </li>
          <li class="cc-line">
            <div><strong>Music &amp; video</strong><span>12 Mar · on 5 Apr bill</span></div>
            <b>₹649</b>
          </li>
          <li class="cc-line">
            <div><strong>Cloud backup</strong><span>25 Mar · rolls to 5 May bill</span></div>
            <b>₹250</b>
          </li>
        </ul>
      </div>
    </div>
  </section>

  <section class="wrap summary-wrap" id="summary" aria-label="Last working day summary">
    <div class="wrap-band reveal">
      <div class="wb-copy">
        <h2>Last working day summary</h2>
        <p>Every direct debit, loan, and credit card bill totalled before salary lands.</p>
      </div>
      <div class="wb-stats">
        <div>
          <b class="count-num" data-count="28700">₹28,700</b>
          <span>Direct debits</span>
        </div>
        <div>
          <b class="count-num" data-count="14600">₹14,600</b>
          <span>Card bills</span>
        </div>
        <div>
          <b class="count-num is-green" data-count="43300">₹43,300</b>
          <span>March total</span>
        </div>
      </div>
    </div>
  </section>

  <section class="wrap section" id="how" aria-label="How TickPocket works">
    <div class="sec-head reveal">
      <h2>Three calm beats every month</h2>
      <p>Red only speaks when money is about to leave. Everything else stays quiet until you want it.</p>
    </div>
    <div class="rhythm">
      <article class="tile tile-red reveal" style="--st:0">
        <div class="tile-top">{icon('barbell')}<span>2 days before</span></div>
        <h3>Ask before you pay</h3>
        <p>Your phone asks whether to keep or cancel — naming the card and which bill date the renewal lands on. Cancel comes with a drafted note.</p>
      </article>
      <article class="tile tile-yellow reveal" style="--st:1">
        <div class="tile-top">{icon('credit-card')}<span>Every Sunday</span></div>
        <h3>Ten-second card check</h3>
        <p>Type each card’s current running total once a week. If spend is creeping over your plan, you see it weeks before statement day.</p>
      </article>
      <article class="tile tile-green reveal" style="--st:2">
        <div class="tile-top">{icon('calendar-check')}<span>Last working day</span></div>
        <h3>One clean wrap-up</h3>
        <p>Direct debits, loans, and upcoming card bills added up once before payday — ready inside the app and on Android.</p>
      </article>
    </div>
  </section>

  <section class="wrap section" id="cycles" aria-label="Credit card statement cycles">
    <div class="cycle-grid">
      <div class="cycle-copy reveal">
        <h2>Know which bill a charge lands on</h2>
        <p>Set a card’s close day and due day once. Renewals before the close hit the next bill; renewals after roll automatically to the following month.</p>
        <div class="cycle-toggle" role="group" aria-label="Compare renewal date">
          <button type="button" class="cyc-tab is-on" data-cycle="before" aria-pressed="true">Renews 8 Mar</button>
          <button type="button" class="cyc-tab" data-cycle="after" aria-pressed="false">Renews 25 Mar</button>
        </div>
        <p class="cycle-note" id="cycle-note">Before the 20 Mar close — Gym (₹1,499) is included in the <strong>5 Apr</strong> bill, with a reminder 3 days early.</p>
      </div>

      <div class="cycle-stage reveal" id="cycle-stage" data-mode="before">
        <div class="timeline-head">
          <span>Blue card window</span>
          <strong id="cycle-badge">5 Apr bill</strong>
        </div>
        <div class="cycle-rail" aria-hidden="true">
          <div class="rail-seg rail-open"></div>
          <div class="rail-seg rail-next"></div>
          <div class="rail-pin" id="cycle-pin"></div>
        </div>
        <div class="cycle-dates">
          <div><b>21 Feb</b><span>Window opens</span></div>
          <div class="is-close"><b>20 Mar</b><span>Statement closes</span></div>
          <div><b>5 Apr</b><span>Bill due</span></div>
          <div><b>5 May</b><span>Next bill</span></div>
        </div>
        <div class="cycle-result">
          <div>
            <strong id="cycle-item">Gym · ₹1,499</strong>
            <span id="cycle-sub">8 Mar charge · inside open cycle</span>
          </div>
          <b id="cycle-due">Due 5 Apr</b>
        </div>
      </div>
    </div>
  </section>

  <section class="promises" aria-label="What we never ask for">
    <div class="wrap promises-grid">
      <div class="promise reveal" style="--st:0"><h3>No bank login</h3><p>You enter what you pay for. Nothing reads your accounts or messages.</p></div>
      <div class="promise reveal" style="--st:1"><h3>No card numbers</h3><p>A card is only a name, a colour, and optional close and due days.</p></div>
      <div class="promise reveal" style="--st:2"><h3>No account to begin</h3><p>Start immediately. Add an account later to sync Android and web.</p></div>
    </div>
  </section>

  <section class="wrap end-wrap">
    <div class="end-card reveal">
      <div>
        <h2>Put next month in order.</h2>
        <p>Free on the web and Android. iPhone is on its way.</p>
      </div>
      <div class="end-actions">
        <a class="btn btn-white" href="{WEB_URL}">Add my month</a>
        <a class="btn btn-outline-white" href="{APK_URL}">Android APK</a>
      </div>
    </div>
  </section>
</main>

<footer class="site-foot">
  <div class="wrap foot">
    <span><strong>TickPocket</strong> · © 2026</span>
    <nav aria-label="Help and policies">
      <a href="/privacy">Privacy</a>
      <a href="/terms">Terms</a>
      <a href="/support">Support</a>
      <a href="/delete-account">Delete account</a>
    </nav>
  </div>
</footer>

<script src="/home.js" defer></script>
</body>
</html>
'''

(ROOT / 'site/index.html').write_text(html)
print('Wrote site/index.html')
