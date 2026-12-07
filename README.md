# Bill Collector

Bill Collector is a local-first SwiftUI app for tracking monthly bills on iPhone and iPad. The overview shows the total due, the next bill, and a date-ordered schedule. Tap Upcoming or Overdue to filter it.

Tap a bill to edit it. Choose **Mark paid** from its menu or swipe right to move its due date forward one month. The new amount is an estimate until you confirm it.

## Run

Open `Bill Collector.xcodeproj` in Xcode 26 or later. Choose the shared **BillCollector** scheme and a simulator or device running iOS or iPadOS 26 or later. Run the app with ⌘R or run the model and interface tests with ⌘U.

## Existing bills

An upgrade with the original bundle identifier imports bills from the previous app’s local archive. The original archive is retained. Subsequent changes are saved on the device.

## Contributors

Christopher Garcia

## License

MIT. See [LICENSE](LICENSE).
