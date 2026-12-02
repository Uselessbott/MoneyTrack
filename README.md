# MoneyTrack (BUILT WIT AI)

A fully offline expense, credit, and loan tracker built with Flutter.

No login. No cloud. No analytics. Everything is stored on your device.

## Features

### Expenses
- Log daily spending with amount, title, date, and optional note
- Edit or delete any entry
- See total spent and net spent (expenses − credits)
- Tap "Net spent" to see the combined transaction history

### Credits
- Log money received (salary, refunds, gifts, etc.)
- Reduce your net spent in real time
- Same edit/delete actions as expenses

### Loans
- Track EMIs and loans with fixed or custom monthly payments
- Per-installment tracking — mark individual months paid/unpaid
- Progress bar on the detail screen
- Marking a month paid auto-creates a linked expense
  (title: `<loan name> — Month N of M`)
- Deleting the loan deletes its auto-created expenses
- Archive loans when fully done
- Both directions supported: **I borrowed** (you owe) and **I lent** (owed to you)

### Home-screen widget (Android)
- Lists your loans and lends with the **nearest due date first**
- Each row shows the name, an **OWE** / **LENT** tag, the next installment amount,
  its due date, and a "due in / overdue" label
- Overdue items are highlighted; the list scrolls, so all loans/lends are visible
- Resizable horizontally and vertically (if your launcher supports widget resizing)
- Tap the widget or a row to open the app, or the refresh icon to recalculate
- Refreshes automatically whenever loans change in the app, on device reboot,
  and at least every 30 minutes
- Add it from the launcher: long-press the home screen → **Widgets** → **Loans & Lends**

### Calendar
- Month grid with colored dots:
   - 🔴 Expense activity
   - 🟢 Credit activity
   - 🔵 Loan installment due
- Tap a day to preview that day's activity
- Tap "Open" for the full day detail screen

### Notifications
- Local Android notifications for loan due dates
- 3 days before and 1 day before the due date, at 9:00 AM local time
- Marking a month paid cancels that month's reminders
- No overdue spam, no recurring daily pings

## Tech

- Flutter with Material 3
- `sqflite` for local SQLite storage
- `flutter_local_notifications` for reminders
- `timezone` for timezone-aware scheduling
- `intl` for date and currency formatting

## Requirements

- Flutter 3.x with Dart 3.x
- Android SDK 34+ (compileSdk 35 recommended)
- No iOS support tested (may work with adjustments)
- No web support (uses `sqflite`, which is mobile-only)

## Setup

1. Clone the repo:
   ```bash
   git clone https://github.com/uselessbot/MoneyTrack.git
   cd MoneyTrack
