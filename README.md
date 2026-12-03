# AdSearchKit

AdSearchKit is a Swift framework for interacting with Apple's AdServices API to retrieve Apple Search Ads attribution data. This framework allows developers to access valuable campaign information, such as campaign IDs and ad group IDs, helping them track app download sources and analyze campaign performance.

## Features

- **Fetch Attribution Data**: Retrieves attribution data from Apple's AdServices API using an attribution token.
- **Detailed Campaign Insights**: Access campaign, ad group, keyword and ad IDs, ad placement, and tap-through or view-through claim type.
- **Error Handling**: Handles potential errors, such as invalid tokens or network issues.
- **Automatic Retries**: Retries `404` and `500` responses every 5 seconds, up to 3 times, as recommended by Apple.
- **Sandbox Mode**: Supports sandbox testing with a default `sandboxOrgId`.

## Requirements

- **iOS** 15.0+
- **iPadOS** 15.0+
- **Mac Catalyst** 15.0+
- **macOS** 12.0+
- **visionOS** 1.0+

Apple Ads campaigns run on the App Store for iPhone and iPad. On other platforms the attribution API is available, but there may be no ad attribution to return.

## Usage

Import the framework:

```swift
import AdSearchKit
```

Use the attribution method to retrieve campaign attribution data:

```swift
AdSearch.attribution { attribution in
    switch attribution {
    case .success(let attribution):
        print("Attribution Data: \(attribution)")
    case .failure(let error):
        print("Error: \(error)")
    }
}
```

Or with async/await:

```swift
do {
    let attribution = try await AdSearch.attribution()
    print("Campaign ID: \(attribution.campaignId ?? 0)")
} catch {
    print("Error: \(error)")
}
```

## Installation

### Swift Package Manager

To install AdSearchKit using Swift Package Manager, add the following dependency to your `Package.swift` file:

```swift
dependencies: [
    .package(url: "https://github.com/dimayurkovski/AdSearchKit.git", from: "1.4.1")
]
```

### CocoaPods

To integrate AdSearchKit with CocoaPods, add the following line to your `Podfile`:

```ruby
pod 'AdSearchKit'
```

## Documentation

For more information, visit the [Apple AdServices Documentation](https://developer.apple.com/documentation/adservices).
