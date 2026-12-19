# Kamai Wallet: a feature inside Paytm (iOS prototype, Team Catalyst Three)

**Bank = business money · Wallet = this month's money · Savings = future money**

A SwiftUI + SwiftData prototype for Paytm Hackathon Theme 2 (Wallet). Kamai is shown as a feature inside a simplified Paytm app. It's built for street sellers paid on a business QR, and for workers paid once a month.

## Run
1. Open `KamaiWallet.xcodeproj` in Xcode 26.
2. Pick an iPhone simulator and press ⌘R. Tests: ⌘U (14 unit tests).
3. If you add new files, run `xcodegen generate` (the project is defined in `project.yml`).

## Architecture (MVVM + Clean)
```
Presentation  Host (Paytm home) · Setup (in-app Kamai setup) · Kamai (hub, buckets, pay, insights, grow, sheets)
              SwiftUI Views + @Observable ViewModels, WalletStore (shared state + navigation)
     │ calls
Domain        Entities, UseCases, MoneyRules, Repository protocols: pure Swift
     ▲ implements
Data          SwiftData models + SwiftDataWalletRepository,
              MockHistoryRepository (hardcoded history), RuleBasedInsightService (AI stand-in)
App           AppDependencies (composition root), DebugLaunch
Core          Paytm-style design system: PT tokens, PTCard, buttons, chips…
```
To make it real, swap `MockHistoryRepository` for Paytm transaction data and `RuleBasedInsightService` for an LLM in `AppDependencies`. All money calculations stay in `MoneyRules.swift` and are unit-tested.

## User journey (inside Paytm)
1. **Paytm home:** a contextual Kamai card, e.g. "Last month, rent was paid 3 days late", with **Set up Kamai · 1 minute**.
2. **Setup:** there's no separate sign-up or persona step, because Paytm already knows the user. The steps are:
   - feature intro with consent;
   - analysis;
   - "Month-end crunch likely" insight;
   - bills found;
   - the split (30% of each earning for a seller);
   - "Kamai is on".
3. **Kamai screen:** Safe to spend today, Close the day, alerts, Where your money is, buckets, and recent activity. It links to Buckets, Insights and Grow.
4. **The Paytm home updates:** the Kamai card shows today's safe-to-spend amount and how many bills are ready, and the wallet balance includes the buckets.

## 3-minute demo script
1. Start on the Paytm home (Ramesh, merchant) → **Set up Kamai** → finish setup.
2. On the Kamai screen, tap **+₹100** a few times, then **Close the day**.
3. **⋯ → Demo controls → "Sister sends ₹2,000"** → "Is this money you earned?" → *No, personal*.
4. **Demo → "3 rainy days"** → alert → **See Kamai Advance** (Key Fact Statement) → money goes to the bank, then into the Rent bucket.
5. **Demo → "Skip 5 days"** → bills are autopaid from buckets.
6. **Scan & Pay** → enter more than Ready to spend → choose bank or unlock a bucket.
7. Back on the Paytm home, tap the name → switch to **Sunita (salaried)** → set up → payday plan.

**Debug launch args** (Scheme → Run → Arguments):
- `-account salary`
- `-seed 1`
- `-scene slow|applied`
- `-screen hub|buckets|pay|insights|grow`
- `-sheet close|advance|incoming|payday|demo`
- `-setup intro|insight|buckets|split`

All data is hardcoded and the calendar is simulated. No real money moves.
