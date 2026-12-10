# Serum — brand and store rules

One page for every tool and person that touches the store page or the app copy.

## Positioning

Serum is a personal log for GLP-1 treatment: dose day, estimated level, weight and pen or vial stock, kept on the phone. It never recommends, calculates or changes a dose.

- TR: "İğnen, tek bakışta."
- EN: "Your shot, at a glance."

## Two languages, two jobs

- **Store front (name, subtitle, first three screenshots): plain words.** Say the category and the benefit a stranger understands in one second: "zayıflama iğnesi", "GLP-1", "weight loss shot / jab", "doz günü", "kilo".
- **Inside the app: brand words.** Core (çekirdek), ring (halka), phase (evre), chapter (bölüm). They appear on screenshot 4 and later, never in the name or subtitle.

## Visual

- Lime `#D7FF3A` on near-black `#0A0A0A`. Lime is the one accent; phase colors (amber, teal) only inside the app.
- Icon: lime ring with a centre dot on lime ground (`tools/icons/E-halka-limon.svg`). The ring is the countdown, the dot is the dose. Alternates in the binary for product page tests: `AppIconClassic` (the 1.0 ball) and `AppIconRingDark` (ring on black).
- Store frames: first frame on lime, the rest on black (`tools/store-frames`). Headline condensed bold, one accent word, one line of copy.

## Words to avoid

- Brand drug names in the name, subtitle, keywords and screenshots (guideline 2.3.7). Molecule names are fine.
- Any dose claim: "öner", "hesapla", "ayarla", "recommend", "calculate", "adjust" (guideline 1.4.2). Only negations.
- "Garanti", "kesin", "guaranteed", weight-loss promises.

## Markets

- Primary store language: English (U.S.). Turkish, UK, Australia and Canada have their own name, subtitle and keywords (`APPSTORE.md`). UK and Australia say "jab", the US and Canada "shot".
- Stock unit: pen by default; tirzepatide in Turkey defaults to vials (Mounjaro is sold as a four-vial box there). The user can switch in onboarding or on the stock screen.
