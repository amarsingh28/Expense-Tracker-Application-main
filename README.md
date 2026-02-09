# Expense-Tracker-Application

Expense Pro Tracker is a comprehensive financial management application that helps users track expenses, manage budgets, and gain insights into their spending habits. Built with Flutter and Firebase, it offers a seamless cross-platform experience with real-time data synchronization.

## **Features**

Secure Authentication – Sign up and log in with Firebase Authentication

Smart Expense Management – Track expenses across categories like Food, Travel, Bills, and Shopping

Automated Budget Tracking – Set monthly category budgets with visual progress

Recurring Transactions – Schedule automatic bill and subscription payments

Real-Time Analytics – Interactive charts and monthly spending insights

Smart Notifications – Alerts for budget limits and upcoming payments

Subscription Management – Centralized tracking of subscriptions

## **Tech Stack**

Frontend: Flutter, Dart

Backend: Firebase Authentication, Cloud Firestore

UI Design: Material Design

State Management: setState

## **🌐 Live Web App**

<pre>  👉 https://expense-app-tracker-24835.web.app
   </pre>

## **Installation**
1️⃣ Clone the Repository

git clone 

<pre>  https://github.com/Hasnain-Ali-Waqas/Expense-Tracker-Application.git  </pre>

cd Expense-Tracker-Application

2️⃣ Install Dependencies
flutter pub get

3️⃣ Firebase Setup

Create a Firebase project at firebase.google.com

Enable Email/Password Authentication

Create a Cloud Firestore database

Download config files:

<pre>google-services.json → android/app/ 

GoogleService-Info.plist → ios/Runner/ </pre>

4️⃣ Configure Firebase

Update lib/firebase_options.dart with your Firebase configuration.

5️⃣ Run the App
flutter run

## **Configuration**

The app automatically creates required Firestore collections when a user signs up. No manual database setup is needed.

## **Environment Variables**
Create a .env file with your Firebase configuration:


<pre>FIREBASE_API_KEY=your_api_key 

FIREBASE_PROJECT_ID=your_project_id 

FIREBASE_APP_ID=your_app_id </pre>

