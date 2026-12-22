# CHUC Schedule

Native iOS app and home-screen widgets for the Chukursk college schedule.

## Current implementation
- SwiftUI iOS app
- Persistent WKWebView portal session for sign-in at https://www.chuc.ru/newlk/schedule/
- Manual schedule extraction from the authenticated page
- Shared App Group storage for the app and WidgetKit extension
- Small, Medium and Large widgets
- XcodeGen project definition
- GitHub Actions cloud build on macOS

## Important limitations
The authenticated portal's actual DOM/API has not yet been inspected. The included parser handles the text layout represented by the supplied schedule export, but it must be validated and adjusted against the live logged-in page before claiming reliable automatic extraction.

The schedule export provides lesson start times but does not show lesson end times. The app therefore uses an adjustable default lesson duration (90 minutes) unless an explicit end time is present. This duration must be checked against the college's bell schedule.

WidgetKit controls refresh timing. It can schedule local timeline changes at lesson boundaries, but iOS may delay refreshes. The app does not fetch the portal continuously in the background.

## Build
The GitHub Actions workflow generates the Xcode project with XcodeGen and builds the app and widget for the iOS Simulator. No local Mac is required for this CI build.

To install on a physical iPhone, a valid signing identity and provisioning profile are required. Those are not included in this repository.

## Privacy
- No college password is stored by this project.
- Sign-in happens inside WKWebView on the official college site and its HTTPS identity-provider redirects.
- Do not commit credentials, cookies, provisioning profiles, certificates, or personal schedule exports.
