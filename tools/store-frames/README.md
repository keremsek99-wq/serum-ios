# Store frames

Turns the raw simulator screenshots into App Store images: dark background, kicker, headline, one line of copy and the screen in a device frame.

1. Run the `appstore-screenshots` workflow. Store sizes land on the `appstore-shots` branch as `tr|en/6.9|6.5/<screen>.png`.
2. `git archive origin/appstore-shots tr en | tar -x -C raw`
3. `python3 make_jobs.py raw out > jobs.json && python3 compose.py jobs.json`

Edit the copy in `copy.json`. The first three frames say the category and the benefit in plain words; brand vocabulary (core, phase) comes after. No brand drug names and no dose claims (guidelines 2.3.7 and 1.4.2).
