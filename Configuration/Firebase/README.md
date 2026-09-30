# Firebase configuration

Firebase is optional. A clean checkout must build and launch without Firebase credentials.

## Local setup

1. Register separate Firebase iOS applications for the Development and Production bundle identifiers.
2. Download each app's `GoogleService-Info.plist`.
3. Save the files locally as:
   - `Configuration/Firebase/GoogleService-Info-Development.plist`
   - `Configuration/Firebase/GoogleService-Info-Production.plist`
4. Copy `Configuration/Local.xcconfig.example` to `Configuration/Local.xcconfig` and enable Firebase for the configurations that have valid files.
5. Regenerate the project and build.

The real plist files and `Configuration/Local.xcconfig` are ignored by Git. CI should materialize them from protected secrets immediately before building and remove them afterward.

Do not copy credentials, bundle identifiers, API keys, URLs, or plist files from another application. Do not log plist contents or Firebase credentials. Missing Development credentials cause the Firebase copy phase to skip safely. An enabled Production build fails early when its plist is missing.
