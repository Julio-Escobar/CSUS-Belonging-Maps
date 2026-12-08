# Store privacy form answers

What to fill in for Apple's App Privacy section in App Store Connect and Google Play's Data safety form. These match the privacy policy at https://belongingmaps-api.azurewebsites.net/privacy. If the app starts collecting something new, update the policy and both forms together or a store can reject us for the mismatch.

URLs for both listings:

- Privacy policy URL: https://belongingmaps-api.azurewebsites.net/privacy
- Support URL (Apple): https://belongingmaps-api.azurewebsites.net/support

## Why these answers

- Location never leaves the phone, so neither store counts it as collected. Both say data only processed on the device does not need to be declared.
- Favorites, accessibility settings and the admin login token are saved on the phone only, so they are not collected either.
- Our server keeps request logs (IP address, time, URL, device type) for 3 days. Apple only skips data that is thrown away right after the request, and Google only skips data kept in memory, so 3 days counts. We declare it to be safe.
- Esri (maps) and Azure (server, reset emails) are service providers working for us. Google says sending data to a service provider is not "sharing".
- Nobody can create an account in the app. Admin accounts are made by the team on the server, so Google's in-app account deletion rule should not apply. Both forms still ask about deletion, and the answer is yes, by email.

## Apple App Store Connect: App Privacy

**Do you or your third party partners collect data from this app?** Yes

Data types to check:

| Data type | Why we collect it (purpose) | Linked to the user? | Used for tracking? |
| --- | --- | --- | --- |
| User Content > Photos or Videos | App Functionality (admins add a photo to a listing) | No | No |
| Identifiers > User ID | App Functionality (admin username for signing in) | Yes | No |
| Diagnostics > Other Diagnostic Data | App Functionality (server request logs kept 3 days for security and fixing problems) | No | No |

Leave everything else unchecked. That includes Location (it stays on the phone), Contact Info, Health, Financial Info, Contacts, Browsing History, Search History, Purchases, Usage Data and Sensitive Info.

**Tracking:** No. We don't link data with other companies' data for ads, and we don't share data with data brokers.

Other App Store Connect items:

- Export compliance: already answered in Info.plist (ITSAppUsesNonExemptEncryption = NO). We only use the standard HTTPS built into iOS.
- Sign in info for App Review: the reviewer admin username and password go here. Note that students use the app without signing in and the login is only for admins.

## Google Play Console: Data safety

**Does your app collect or share any of the required user data types?** Yes

**Is all of the user data collected by your app encrypted in transit?** Yes (everything goes over HTTPS)

**Do you provide a way for users to request that their data is deleted?** Yes. Users email csusbelongingmapsdb@outlook.com, as described in the privacy policy.

Data types to declare:

| Category > type | Collected | Shared | Processed ephemerally | Required or optional | Purposes |
| --- | --- | --- | --- | --- | --- |
| Photos and videos > Photos | Yes | No | No | Optional (admins only) | App functionality |
| Personal info > User IDs | Yes | No | No | Optional (only admins sign in) | App functionality, Account management |
| App info and performance > Diagnostics | Yes | No | No | Required | App functionality, Fraud prevention, security, and compliance |

Do not declare Location. Do not declare Name, Email address, Contacts, Messages, Financial info, Health, Web browsing, Device or other IDs or App activity.

Other Play Console items:

- Account deletion URL: leave it out unless Google asks. Users can't create accounts in the app. If Google pushes back, point them to the Data retention and deletion section of the privacy policy.
- Ads: No ads.
- Target audience: 18 and over (college students). The app is not made for kids.
- App access: some features are restricted to admins. Add the reviewer admin login here with a note that students don't need to sign in.
