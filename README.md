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

## Storage and upgrades

[BillStore](BillCollector/BillStore.swift) saves the schedule in `Application Support/Bills.json` on the device. No sign-in or bank credentials are required. [BillDay](BillCollector/Bill.swift) stores a calendar date so a time-zone change won’t shift a due date.

If the JSON file is absent and the original `Documents/bills` archive is available, the app imports it and keeps the archive. The checked-in build uses `com.cmgarcia.BillCollector.dev`, which has a separate data container. An in-place upgrade needs the original bundle identifier and access to the original container.

[Model and storage tests](BillCollectorTests/BillStoreTests.swift) · [UI workflow test](BillCollectorUITests/BillFlowTests.swift)

## License

The [MIT License](LICENSE) permits free use, modification, and distribution, including in commercial products. Keep Christopher Garcia’s copyright notice and the MIT permission notice in all copies or substantial portions of the software.
