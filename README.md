# Kurchu App 🚀

**Kurchu** is a comprehensive, mobile-first business operating system built with Flutter. Designed to empower businesses with an all-in-one platform for managing operations, clients, and teams directly from their mobile devices.

## 🌟 Key Features

The application is structured into a robust, feature-rich modular architecture:

- **🔐 Authentication & Security:** Secure login, registration, and session management using Supabase.
- **📊 Dashboard & Analytics:** Real-time overview of business metrics and analytics.
- **📅 Bookings & Scheduling:** Manage appointments, consultation bookings, and service scheduling.
- **💼 CRM & Leads:** Track potential leads, client proposals, and manage customer relationships.
- **📁 File Management:** Secure cloud storage and file sharing capabilities.
- **💬 Messaging & Notifications:** Integrated chat for team and client communication, powered by real-time push notifications.
- **💳 Payments & Contracts:** Handle invoicing, payments, and contract management seamlessly.
- **🎯 Task & Project Management:** Organize team tasks, track project progress, and manage resources.
- **🤖 AI Center:** Leverage artificial intelligence for business insights and automation.
- **👥 Team Management:** Roles, permissions, and staff scheduling.
- **📚 Learning & Support:** Internal knowledge base and dedicated support modules.
- **🔗 Referrals:** Built-in referral tracking and management system.

## 🛠 Tech Stack

- **Framework:** [Flutter](https://flutter.dev/) (Dart)
- **State Management:** [Riverpod](https://riverpod.dev/) (`flutter_riverpod`)
- **Backend & Database:** [Supabase](https://supabase.com/) (`supabase_flutter`)
- **Routing:** [GoRouter](https://pub.dev/packages/go_router)
- **Push Notifications:** Firebase Cloud Messaging (`firebase_messaging`, `flutter_local_notifications`)
- **Networking:** [Dio](https://pub.dev/packages/dio)
- **Local Storage:** Secure storage (`flutter_secure_storage`)
- **UI & Animations:** `iconsax`, `lottie`, `shimmer`, `fl_chart`, `flutter_staggered_animations`

## 📁 Project Structure

The project follows a feature-first architectural pattern under the `lib/` directory:

```text
lib/
├── core/                   # Core utilities, theme, networking, and common widgets
├── features/               # Feature modules
│   ├── ai_center/          # AI capabilities
│   ├── analytics/          # Data visualization
│   ├── auth/               # Authentication flows
│   ├── bookings/           # Scheduling system
│   ├── contracts/          # Legal and agreements
│   ├── dashboard/          # Main overview UI
│   ├── files/              # Document management
│   ├── leads/              # CRM leads tracking
│   ├── learning/           # Educational resources
│   ├── messages/           # Real-time chat
│   ├── notifications/      # Push and in-app alerts
│   ├── payments/           # Financial transactions
│   ├── projects/           # Project boards
│   ├── proposals/          # Client proposals
│   ├── referrals/          # Referral programs
│   ├── services/           # Service catalog
│   ├── settings/           # App configuration
│   ├── support/            # Help desk
│   ├── tasks/              # To-do lists
│   └── team/               # Staff management
└── main.dart               # Application entry point
```

## 🚀 Getting Started

### Prerequisites

- Flutter SDK (v3.11.5 or higher)
- Dart SDK
- Android Studio / Xcode for emulators

### Installation

1. **Clone the repository:**
   ```bash
   git clone <repository-url>
   cd kurchuapp
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Code Generation:**
   Many models use `freezed` and `json_serializable`. Run the build runner to generate the necessary files:
   ```bash
   flutter pub run build_runner build --delete-conflicting-outputs
   ```

4. **Environment Setup:**
   Ensure you have configured your environment variables (Supabase URL, Anon Key, Firebase Config) in the respective configuration files or `.env` file.

5. **Run the App:**
   ```bash
   flutter run
   ```

## 📦 Build for Production

To generate an Android App Bundle (`.aab`) for the Google Play Store:
```bash
flutter build aab
```

To build for iOS:
```bash
flutter build ipa
```

## 📄 License

Proprietary Software - Kurchu App. All rights reserved.
