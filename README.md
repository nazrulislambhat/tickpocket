<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="branding/logo/stacked-on-dark.svg">
    <img src="branding/logo/stacked-colour.svg" alt="TickPocket" width="300">
  </picture>
</p>

<p align="center">
  <strong>Your schedule and your to-dos in one app, kept clearly apart.</strong>
</p>

<p align="center">
  Coming soon to the web, Mac, Android and iPhone.
</p>

> [!NOTE]
> The new TickPocket is being designed and isn't ready to install yet. The code
> in this repo is still the earlier payments app. Its notes are in
> [`docs/payments-app.md`](docs/payments-app.md).

## The idea

A two-hour study session and "buy milk" are different kinds of things, so
TickPocket treats them differently.

| | Schedule | To-do |
|---|---|---|
| What it is | Something with a start and an end | Something to get done |
| How it looks | A coloured block on your day | A circle in a list |
| When it's over | It fades | You tick it, and it disappears |

Write "report 3 hours" and it goes on your schedule, in the next free slot.
Write "call the bank at 5" and it goes on your list, with a reminder. One tap
moves it to the other side.

## Designs

These are design pictures with made-up items, not screenshots of a finished app.

### Web

<table>
  <tr>
    <td width="50%" valign="top"><img src="docs/designs/web-today-light.png" alt="Today in light mode: the schedule on the left and to-dos on the right"><br>Today, light</td>
    <td width="50%" valign="top"><img src="docs/designs/web-today-dark.png" alt="Today in dark mode"><br>Today, dark</td>
  </tr>
  <tr>
    <td valign="top"><img src="docs/designs/web-week-light.png" alt="Seven days side by side, with to-dos in a row above the hours"><br>Week</td>
    <td valign="top"><img src="docs/designs/web-month-light.png" alt="A month with coloured events and a count of to-dos on each day"><br>Month</td>
  </tr>
  <tr>
    <td valign="top"><img src="docs/designs/web-add-light.png" alt="The Add window with time, repeat, label, icon and reminders"><br>Adding something</td>
    <td valign="top"><img src="docs/designs/web-new-label-light.png" alt="A new label with a name, a colour and an icon"><br>A new label</td>
  </tr>
</table>

### Mac

<table>
  <tr>
    <td width="50%" valign="top"><img src="docs/designs/mac-light.png" alt="The Mac app in light mode, with what's next in the menu bar"><br>Light</td>
    <td width="50%" valign="top"><img src="docs/designs/mac-dark.png" alt="The Mac app in dark mode"><br>Dark</td>
  </tr>
</table>

### Android and iPhone

<table>
  <tr>
    <td width="20%" valign="top"><img src="docs/designs/android-today-light.png" alt="Android: Today in light mode"><br>Android, Today</td>
    <td width="20%" valign="top"><img src="docs/designs/android-week-light.png" alt="Android: the week as one list"><br>Android, Week</td>
    <td width="20%" valign="top"><img src="docs/designs/android-add-light.png" alt="Android: adding something"><br>Android, Add</td>
    <td width="20%" valign="top"><img src="docs/designs/android-today-dark.png" alt="Android: Today in dark mode"><br>Android, dark</td>
    <td width="20%" valign="top"><img src="docs/designs/iphone-today-light.png" alt="iPhone: Today in light mode"><br>iPhone, Today</td>
  </tr>
</table>

## Planned features

- **Day, week and month**, with what's next outlined in red
- **Natural typing:** "swim every Tuesday 6 to 7pm remind me 10 min before #health"
- **Reminders** at the time, 5, 10, 15 or 30 minutes before, an hour before, or your own
- **Repeats:** daily, weekdays, weekly, monthly or custom
- **Labels** with a colour and an icon, one for each item
- **Google Calendar** sync both ways, for the schedule only
- **Sync** across devices, and everything works offline
- **Light and dark mode**

## The plan

There is no release date yet. The order is:

1. Design (now)
2. Shared logic, server, sign-in and sync
3. Web app
4. Mac app
5. Android app
6. Google Calendar, and features that arrive on every platform the same day
7. iPhone app, then launch

## How it will be built

| Part | Technology |
|---|---|
| Web | React and TypeScript |
| Android | Kotlin and Jetpack Compose |
| Mac and iPhone | Swift and SwiftUI |
| Shared logic | Kotlin Multiplatform |
| Server | TypeScript and Postgres on Railway |

## What's in this repo today

- `website/`: tickpocket.com
- `branding/`: logo, icons and the [brand guide](branding/brand-guide.pdf)
- `docs/designs/`: the pictures above
- Everything else belongs to the earlier payments app. See
  [`docs/payments-app.md`](docs/payments-app.md)

Write the name as TickPocket: capital T, capital P, no space.

---

A [StackNothing](https://stacknothing.com) product.
