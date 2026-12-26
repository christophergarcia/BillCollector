<h1 align="center">
  <img src="Website/assets/icon-256.png" width="80" alt=""><br>
  Bill Collector
</h1>

<p align="center">Track monthly bills on iPhone and iPad. See what’s due next, mark bills paid, and carry estimates into next month without connecting a bank account.</p>

<p align="center">
  <a href="https://cmgarcia.com/billcollector/">Product page</a> ·
  <a href="https://cmgarcia.com/billcollector/#tour">App tour</a> ·
  <a href="https://cmgarcia.com/">Christopher Garcia</a>
</p>

<p align="center">
  <img src="Website/assets/overview_light.png" width="29%" alt="Overview showing total due, the next bill, and upcoming and overdue counts">
  &nbsp;
  <img src="Website/assets/editor_light.png" width="29%" alt="Editing the amount and due date of an estimated electricity bill">
  &nbsp;
  <img src="Website/assets/overview_dark.png" width="29%" alt="The bill schedule in dark mode with overdue and estimated amounts marked">
</p>

## From one statement to the next

1. **Add a bill.** Enter its name, amount, and due date. Turn on **Estimated amount** if the statement hasn’t arrived yet.
2. **Check the schedule.** Bills appear in due-date order. Tap **Upcoming** or **Overdue** to narrow the list. On wider screens, the overview sits beside the schedule.
3. **Record a payment.** After paying the bill, swipe right and tap **Mark paid**, or use the bill’s menu. The app advances the due date by one month and marks the carried amount as an estimate.
4. **Reconcile the estimate.** If the next statement matches, choose **Confirm amount**. If it changed, edit the bill, enter the new amount, and turn off **Estimated amount**.

For example, mark a $78.40 electricity bill due April 12 as paid. You’ll see a $78.40 estimate due May 12. That estimate counts toward **Total Due**. Marking a bill paid updates your schedule. You still pay the provider separately.

## Run in Xcode

Open `Bill Collector.xcodeproj`, select the **BillCollector** scheme, and choose an iPhone or iPad running iOS or iPadOS 26 or later. The project builds with Xcode 27.2. Press **⌘R** to run or **⌘U** to run the tests.

A fresh Debug install in Simulator starts with four sample bills. You can edit or delete them. They won’t reappear on the next launch.

```sh
xcodebuild -project "Bill Collector.xcodeproj" -scheme BillCollector \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

## Repeatable tests

### Builds, pushes and releases

Each app build starts with `Scripts/prebuild.sh --quick`. The first build compiles a small local Swift package on macOS from the same model and test files used on iOS. Later builds reuse compiler output and rerun the regular model and storage tests. A failure stops the build.

Committing runs no extra tests. Install the [pre-push hook](Scripts/pre-push) once per clone after setting up the browser dependencies below. The hook checks each distinct outgoing revision in a clean directory on a disposable iPhone 17 Simulator and in Chrome. Include the scripts and test sources in the outgoing commit. Uncommitted changes stay out of the run.

```sh
install -m 755 Scripts/pre-push "$(git rev-parse --git-path hooks/pre-push)"
```

The hook uses `~/.cache/app-checks/venv/bin/python` by default. Set `APP_CHECKS_PYTHON` to an absolute Python path for another virtual environment.

For pushes and releases, boot one iPhone Simulator or pass its UDID as the final argument to [`Scripts/verify.sh`](Scripts/verify.sh).

| When | Run from the project root |
| --- | --- |
| Push | `Scripts/verify.sh --push && python Scripts/check_web.py --push` |
| Release | `Scripts/verify.sh && python Scripts/check_web.py` |

Both commands run the full macOS suite including seeded fuzzing, then run regular model, UI and accessibility tests in an optimized Simulator build. Fuzzing runs once on the Mac. Pushes exercise scrolling without enforcing performance limits. Releases also run the dedicated performance test and check its Xcode result bundle.

The review checks a 120-bill schedule, runs the accessibility inspector on controls, samples the rendered title and Add Bill contrast at 4.5 to 1 or better, and verifies that the heading grows and fits at a larger text size. The existing workflows exercise edits, payment and relaunch in temporary storage.

The Simulator limits are 8 seconds to usable content and 9 seconds for the first and each repeated fast swipe pair, including XCTest waits. The check also requires at least two recorded measurements of each metric. Peak physical memory must stay at or below 96 MB and scroll plus deceleration at or below 3.4 seconds. These regression limits depend on the fixture and device. Screen-reader review and physical-device profiling remain separate.

### Product page

Install Google Chrome and run `python -m pip install playwright==1.66.1 axe-playwright-python==0.1.10` in a Python 3.12 virtual environment. [The browser checks](Scripts/check_web.py) load only local files. They exercise light and dark previews, playback, keyboard and touch navigation, reduced motion, and axe WCAG audits on phone and desktop layouts. They check that the GitHub link includes its visible label and that the header wraps at 200% text size. Use `--seed 45329` to replay the tour order.

Release limits are 2.5 seconds to usable controls, 32 MiB of JavaScript heap sampled before and after interaction, and 500 ms to respond to each fast scroll.

### Individual checks

Replay the full macOS suite independently with a decimal 64-bit seed.

```sh
BILL_FUZZ_SEED=45329 Scripts/prebuild.sh --fuzz
```

[BillFuzzTests](BillCollectorTests/BillFuzzTests.swift) runs 100,512 randomized cases per pass. These include 80,000 payment, ordering and filter checks, 20,000 currency checks across four locales, and 512 actions on 32 temporary schedules. Each schedule also tests damage and recovery. Failures include the seed and case or action sequence. Keep new model and test files in the Xcode script phase’s input list so its sandbox can read them.

Press **⌘U** to run the same suites on iOS and both UI workflows. The seeded UI test uses seed `45329` to select filters, navigate, change estimate status, swipe a 120-bill schedule and check persistence after relaunch. Both Debug and Release test launches use temporary schedules isolated from the normal bill file.

## Storage and upgrades

[BillStore](BillCollector/BillStore.swift) saves the schedule in `Application Support/Bills.json` on the device. No sign-in or bank credentials are required. [BillDay](BillCollector/Bill.swift) stores a calendar date so a time-zone change won’t shift a due date.

A schedule with an impossible date or repeated bill ID triggers the existing load error. The file remains intact for repair and retry.

If the JSON file is absent and the original `Documents/bills` archive is available, the app imports it and keeps the archive. The checked-in build uses `com.cmgarcia.BillCollector.dev`, which has a separate data container. An in-place upgrade needs the original bundle identifier and access to the original container.

[Model and storage tests](BillCollectorTests/BillStoreTests.swift) · [UI workflow tests](BillCollectorUITests/BillFlowTests.swift)

## License

The [MIT License](LICENSE) permits free use, modification, and distribution, including in commercial products. Keep Christopher Garcia’s copyright notice and the MIT permission notice in all copies or substantial portions of the software.
