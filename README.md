<p align="center">
  <img src="mobile/belonging_maps_app/assets/belonging_maps_logo.png" alt="Belonging Maps logo" width="160">
</p>

# CSUS Belonging Maps App

## About the Project

Belonging Maps is a mobile app for Sacramento State students, faculty and staff. It helps people find places, programs and resources on campus and across the Sacramento region where they feel they belong, with a focus on the SOMOS, Ummah and Ubuntu communities. The app shows interactive ArcGIS maps of campus and community locations, along with announcements, scholarships, job opportunities and ways to give feedback. Staff from Inclusive Excellence can sign in as administrators and update the content themselves, so the app stays current without a developer.

**Why it was created:** the Belonging Maps already existed as websites. This app brings them to the phone in a form that is easier to use, so more students can find them and build connections in the Sacramento community.

The app is built with Flutter for iPhone and Android. It talks to an ASP.NET Core Web API with an Azure SQL database, hosted on Azure App Service.

## About the Belonging Maps
The Belonging Maps is a collaborative project between Sacramento State's Inclusive Excellence and the Department of Geography. This innovative, multimedia resource helps students, faculty, staff, and prospective Hornets discover places and programs that foster connection, support, and a sense of community. Each community map includes two complementary features: the Campus Belonging Map, which highlights campus spaces, organizations, and services designed to help people thrive at Sac State; and the Regional Community Belonging Map, which introduces users to local businesses, cultural centers, and community organizations that reflect the vibrancy of the Sacramento region. Together, these maps strengthen pathways between the university and the community, supporting student engagement, well-being, and success.
For more information about the Belonging Maps, please visit their site [here](https://www.csus.edu/president/inclusive-excellence/belonging-education-support/belonging-maps.html).

## Features

- **Campus Maps:** the interactive campus map, gender-neutral bathrooms, lactation rooms, and the SOMOS, Ummah and Ubuntu campus maps
- **Community Maps:** SOMOS, Ummah and Ubuntu maps of the Sacramento region
- **Map tools:** search, layer filters, browse locations, zoom, your current location and location info cards with directions, contact links, social media and sharing
- **Explore Storymaps:** each community's ArcGIS StoryMap, opened inside the app
- **Announcements:** campus and community resources, with search
- **Scholarships:** search, application links and deadlines
- **Job Opportunities:** opens the Sacramento State Handshake job board
- **Favorites:** saved locations and scholarships
- **Contact Us:** buttons that open each community's feedback surveys
- **Accessibility Settings:** a color-safe palette and a high-contrast fallback; the app also follows the phone's dark mode
- **About Us:** project information, app version and privacy policy
- **Administrator tools:** Administrator Login, add, edit and delete content, Change Password, and Forgot password? with an emailed reset code

## Screenshots

### Welcome and Navigation
The Welcome screen opens Campus Maps, Community Maps and About Us. The hamburger menu reaches every page; signed-in administrators also see the ADMIN PANEL.

<p>
  <img src="readme-images/welcome.jpg" alt="Welcome screen" width="220">
  <img src="readme-images/menu.jpg" alt="Hamburger menu" width="220">
  <img src="readme-images/admin-menu.jpg" alt="Hamburger menu with ADMIN PANEL" width="220">
</p>

### Campus Maps
Choose a campus-wide map or a community's campus map. Pins show campus centers, resources, food and more.

<p>
  <img src="readme-images/campus-maps.jpg" alt="Campus Maps page" width="220">
  <img src="readme-images/campus-map.jpg" alt="SOMOS Campus Map" width="220">
</p>

### Community Maps
Each community map shows businesses, food, religious and cultural centers, services and public art around Sacramento. Tap a pin to open its info card.

<p>
  <img src="readme-images/community-maps.jpg" alt="Community Maps page" width="220">
  <img src="readme-images/community-map.jpg" alt="SOMOS Community Map" width="220">
  <img src="readme-images/location-info.jpg" alt="Location info card" width="220">
</p>

### Scholarships, Job Opportunities and Favorites
Search scholarships and open their links, browse the Handshake job board, and keep saved items in Favorites.

<p>
  <img src="readme-images/scholarships.jpg" alt="Scholarships" width="220">
  <img src="readme-images/job-opportunities.jpg" alt="Job Opportunities" width="220">
  <img src="readme-images/favorites.jpg" alt="Favorites" width="220">
</p>

### Contact Us and About Us
Contact Us opens each community's feedback survey. About Us explains the project and shows the app version.

<p>
  <img src="readme-images/contact-us.jpg" alt="Contact Us" width="220">
  <img src="readme-images/about-us.jpg" alt="About Us" width="220">
</p>

### Accessibility
Accessibility Settings offers a color-safe palette and a high-contrast fallback. The app also switches to dark mode with the phone.

<p>
  <img src="readme-images/accessibility-settings.jpg" alt="Accessibility Settings" width="220">
  <img src="readme-images/color-safe-palette.jpg" alt="Color-safe palette on" width="220">
  <img src="readme-images/dark-mode.jpg" alt="Dark mode" width="220">
</p>

### Administrator Tools
Administrators sign in to add, edit and delete Announcements, Scholarships and Contact Us buttons. They can change their password, or reset it with a code sent by email.

<p>
  <img src="readme-images/admin-login.jpg" alt="Administrator Login" width="220">
  <img src="readme-images/announcements-add.jpg" alt="Adding an announcement" width="220">
  <img src="readme-images/change-password.jpg" alt="Change Password" width="220">
  <img src="readme-images/reset-password.jpg" alt="Reset Password" width="220">
</p>

### Backend API
Every endpoint can be viewed and tried in Swagger.

<img src="readme-images/swagger.jpg" alt="Swagger page listing the API endpoints" width="600">

## Tech Stack

| Part | Technology |
|---|---|
| Mobile app | Flutter (Dart 3.8+) for iOS 17+ and Android (API 28+, 64-bit) |
| Maps | ArcGIS Maps SDK for Flutter |
| Mobile packages | `geolocator`, `webview_flutter`, `shared_preferences`, `image_picker`, `share_plus`, `url_launcher`, `http`, `flutter_dotenv` |
| Backend | ASP.NET Core Web API (.NET 10), JWT Bearer auth, BCrypt, rate limiting, Swagger |
| Database | Azure SQL, using Entity Framework Core (stores listings and uploaded images) |
| Hosting | Azure App Service |
| Email | Azure Communication Services with Managed Identity (admin password reset) |
| Testing and CI | `flutter test`, `integration_test`, xUnit (`WebApplicationFactory` + EF InMemory), GitHub Actions |

## Project Structure

```text
mobile/belonging_maps_app/   Flutter app
  lib/screens/               one file per screen
  lib/services/              API calls, login, settings
  assets/data/               campus map locations (JSON)
  test/                      Flutter tests
backend/
  BelongingMaps.API/         ASP.NET Core Web API
    Controllers/             API endpoints
    Models/                  database tables
    Migrations/              database changes
  BelongingMaps.API.Tests/   xUnit tests
.github/workflows/ci.yml     automated checks on pull requests
```

## Getting Started

### What you need
- [Flutter](https://docs.flutter.dev/get-started/install) (stable channel; CI uses `3.41.6`)
- [.NET 10 SDK](https://dotnet.microsoft.com/download) and SQL Server (e.g., LocalDB, SQL Express, or Azure SQL), only to run the backend on your own computer
- Android Studio (Android SDK 36, NDK `28.2.13676358`, Java 11, 64-bit emulator) or Xcode with CocoaPods (for iOS on macOS)

### 1. Download the code
```bash
git clone https://github.com/Julio-Escobar/CSUS-Belonging-Maps.git
cd CSUS-Belonging-Maps
```

### 2. Run the mobile app
```bash
cd mobile/belonging_maps_app
cp .env.example .env
flutter pub get
dart run arcgis_maps install
flutter run --dart-define-from-file=.env
```

`dart run arcgis_maps install` downloads the machine-specific ArcGIS native binaries (which are gitignored). Because `.env` is not bundled as a Flutter asset, pass `--dart-define-from-file=.env` (or individual `--dart-define=KEY=VALUE` flags) when running locally.

In `.env`, set `API_BASE_URL` to the backend you want to use, with no trailing slash:

| Where the backend runs | `API_BASE_URL` |
|---|---|
| Hosted on Azure (easiest) | `https://belongingmaps-api.azurewebsites.net` |
| Your computer, iOS Simulator | `http://localhost:5162` |
| Your computer, Android emulator | `http://10.0.2.2:5162` |
| Real phone (same Wi-Fi) | `http://<your-LAN-IP>:5162` (run backend with `--urls http://0.0.0.0:5162`) |

Also fill in `ARCGIS_API_KEY` and `ARCGIS_LICENSE_KEY` (ask the team for the values). Never commit `.env`. On iOS physical devices, select your Apple Signing Team in Xcode if needed.

### 3. Run the backend on your computer (optional)
You only need this if you are changing the backend. The app can use the hosted one.

1. Put the SQL Server connection string in `backend/BelongingMaps.API/appsettings.Development.json` (gitignored), or set the `ConnectionStrings__DefaultConnection` environment variable.
2. To seed a local `admin` user on startup, set `SEED_ADMIN_PASSWORD` (unset it afterward if you don't want the password reset on every restart). Optionally set `Jwt:Key` (at least 32 characters) so admin logins survive restarts.
3. Start the API:
   ```bash
   cd backend/BelongingMaps.API
   dotnet run
   ```
4. Open `http://localhost:5162/swagger` to see and try every endpoint.

The API applies any new database migrations when it starts.

## Deployment

**Backend:** the API runs on Azure App Service at `https://belongingmaps-api.azurewebsites.net`. Configure these app settings in Azure (not in code), enable the App Service's **Managed Identity** with access to Azure Communication Services, and allow Azure SQL firewall access:

- `ConnectionStrings:DefaultConnection` — Azure SQL connection string
- `Jwt:Key` — signing key (at least 32 characters)
- `Email:AcsEndpoint`, `Email:Sender`, `Email:RecoveryAddress` — Azure Communication Services settings for admin password reset
- Optional: `Swagger:Enabled` (`true` to expose `/swagger` in production), `RateLimit:AuthPerMinute` (default `10`). Do not leave `SEED_ADMIN_PASSWORD` set after initial seeding.

To deploy a new version (requires `az login`; zip the *contents* of `publish/`, including `wwwroot/`, at the root of `app.zip`, and clean `publish/`/`app.zip` afterward):

```bash
dotnet publish backend/BelongingMaps.API -c Release -o publish
# zip the contents of publish/ into app.zip, then:
az webapp deploy -g rg-belongingmaps -n belongingmaps-api --src-path app.zip --type zip
```

**Mobile app:** release builds use `https://belongingmaps-api.azurewebsites.net` automatically (unless overridden with `--dart-define=API_BASE_URL=https://...`). Make sure `dart run arcgis_maps install` has been run, keep ArcGIS keys blank in `.env`, and pass them via `--dart-define`:

- **Android (Google Play):** requires the gitignored `mobile/belonging_maps_app/android/key.properties` (`storePassword`, `keyPassword`, `keyAlias`, `storeFile`) and the upload keystore.
- **iOS (App Store / TestFlight):** requires macOS, Xcode, CocoaPods, and Apple Developer signing for `com.winn.belongingmapsapp`.

```bash
cd mobile/belonging_maps_app
# Android (Google Play)
flutter build appbundle --release --dart-define=ARCGIS_API_KEY=<key> --dart-define=ARCGIS_LICENSE_KEY=<license>
# iOS (App Store / TestFlight), on a Mac with Xcode
flutter build ipa --release --dart-define=ARCGIS_API_KEY=<key> --dart-define=ARCGIS_LICENSE_KEY=<license>
```

Bump `version` (`x.y.z+<build>`) in `pubspec.yaml` before each store upload. The store privacy policy is at `https://belongingmaps-api.azurewebsites.net/privacy`, the support page is at `https://belongingmaps-api.azurewebsites.net/support`, and store privacy form answers are in [docs/store/privacy-form-answers.md](docs/store/privacy-form-answers.md).

## API Endpoints

Reading is public. Adding, editing and deleting require an administrator token from `POST /api/auth/login`.

| Area | Endpoints |
|---|---|
| Login and passwords | `POST /api/auth/login`, `change-password`, `forgot-password`, `reset-password` |
| Announcements | `GET, POST /api/CommunityResources`, `GET, PUT, DELETE /api/CommunityResources/{id}` |
| Scholarships | `GET, POST /api/Opportunities`, `GET, PUT, DELETE /api/Opportunities/{id}` |
| Contact Us | `GET, POST /api/Surveys`, `PUT, DELETE /api/Surveys/{id}` |
| Organization resources | `GET, POST /api/OrganizationResources`, `GET, PUT, DELETE /api/OrganizationResources/{id}` |
| Images | `POST /api/Images`, `GET /api/Images/{id}` |
| Map locations | `GET /api/maps` |

## Testing

**Automated tests**

```bash
# Mobile app (from mobile/belonging_maps_app)
flutter analyze
flutter test

# Backend (from backend/)
dotnet test backend.sln
```

The backend tests use an in-memory database, so they don't need Azure. On every pull request into `dev` or `main`, GitHub Actions ([ci.yml](.github/workflows/ci.yml)) runs `flutter analyze`, `flutter test`, `dotnet build` and `dotnet test`. A pull request should only be merged when these checks pass.

**Manual testing**
- Try any endpoint in Swagger at `/swagger`.
- Run the app and check each page: the maps load, search works, and an administrator can add, edit and delete an announcement.

## Contributing

Create a branch off `dev`, named after the Jira ticket (for example `P1-252-short-description`). Open a pull request into `dev` for a teammate to review.

## Contributors

| Name | Contact |
|---|---|
| Dev Gandhi | [devgandhi@csus.edu](mailto:devgandhi@csus.edu) |
| Aarsh Ganatra | [aganatra2@csus.edu](mailto:aganatra2@csus.edu) |
| Ryan Smith | [rmsmith@csus.edu](mailto:rmsmith@csus.edu) |
| Travis Malizia | [tmalizia@csus.edu](mailto:tmalizia@csus.edu) |
| Gaganjit Singh Virdi | [gvirdi@csus.edu](mailto:gvirdi@csus.edu) |
| Jacob Winn | [thomaswinn@csus.edu](mailto:thomaswinn@csus.edu) |
| Julio Escobar | [jtescobar@csus.edu](mailto:jtescobar@csus.edu) |
| Ezequiel Leom | [ezequielleom@csus.edu](mailto:ezequielleom@csus.edu) |
