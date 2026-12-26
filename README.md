# TrakFin

### Your finances, just a conversation away.

**TrakFin is an AI-powered, voice-first personal finance management application designed to make expense tracking effortless.**

Instead of manually recording every transaction, users can simply speak naturally to log their expenses and income. TrakFin processes conversational input, extracts transaction information and converts it into structured financial records.

The project aims to make personal financial management more accessible, intuitive and consistent through conversational AI.

<p align="center">
  <strong>Speak. Track. Understand.</strong>
</p>

---

## Project Overview

Managing personal finances should not require maintaining spreadsheets or repeatedly filling out transaction forms.

Traditional expense trackers introduce friction into an activity that happens multiple times every day. As a result, users frequently forget transactions, maintain incomplete records and lose visibility into their spending habits.

TrakFin addresses this problem through a voice-first interaction model.

Users can describe their financial transactions in natural language, and the application processes that input to identify relevant transaction details.

**Example:**

> "I spent 450 rupees on dinner using my HDFC debit card."

The intended structured transaction includes:

| Field | Extracted value |
|---|---|
| Amount | ₹450 |
| Transaction type | Expense |
| Category | Food and Dining |
| Payment method | Debit Card |
| Account | HDFC Savings Account |
| Description | Dinner |
| Timestamp | Automatically captured |

The goal is to minimise the effort required to maintain accurate personal financial records.

## Core Features

### 1. Voice-Based Expense Capture

TrakFin introduces a conversational approach to transaction recording.

Users can initiate voice capture and describe their transactions naturally instead of manually entering financial details.

The voice processing workflow is designed to:
- Capture spoken transaction descriptions.
- Convert voice input into processable information.
- Identify transaction amounts and descriptions.
- Recognise income and expense intents.
- Extract relevant financial entities.
- Generate structured transaction records.

The backend exposes a voice capture endpoint:

`POST /capture/voice`

### 2. Intelligent Transaction Processing

The application is designed to transform unstructured transaction descriptions into structured financial records.

Supported transaction scenarios include:

**Expense examples**
- "Spent 250 on coffee."
- "Paid 1,200 for groceries."
- "Took an Uber for 350 rupees."

**Income examples**
- "Received salary of 50,000 in HDFC."
- "Got 500 from Rahul in cash."
- "Received a refund of 200 from Amazon."

The system supports expense and income transaction classification, with the objective of maintaining a consistent financial ledger.

### 3. Automatic Expense Categorisation

TrakFin aims to automatically organise transactions into relevant financial categories using transaction descriptions and contextual information.

Planned categorisation capabilities include:
- Food and Dining
- Transportation
- Shopping
- Groceries
- Healthcare
- Entertainment
- Utilities
- Education
- Travel
- Other expenses

### 4. Offline-First Transaction Capture

Financial tracking should remain accessible even when an internet connection is unavailable.

TrakFin incorporates local transaction persistence using Isar and a pending-synchronisation workflow.

The intended workflow is:

1. User records a transaction.
2. The transaction is persisted locally.
3. The transaction is marked for synchronisation when necessary.
4. Network availability is detected.
5. Pending transactions are synchronised with the backend.

This approach helps prevent transaction loss due to temporary network interruptions.

### 5. Quick-Access Mobile Widget

TrakFin incorporates iOS and Android home-screen widgets to provide quick access to the voice capture experience.

The objective is to reduce the number of interactions required to record an expense.

The broader product vision includes platform-specific quick-access experiences across Android and iOS.

### 6. Income and Expense Tracking

TrakFin supports both outward and inward financial transactions.

The application distinguishes between:
- Expenses: Money leaving an account.
- Income: Money received into an account.

Income examples include salary payments, refunds, received contributions and incoming payments.

Transaction direction is important for maintaining meaningful financial balances and expenditure analytics.

### 7. Notifications

The application includes notification preferences and notification testing functionality.

The broader product roadmap includes contextual reminders for maintaining complete financial records, particularly for significant transactions requiring receipt documentation.

---

## Product Vision and Roadmap

TrakFin is being developed as a broader personal financial management platform.

The following capabilities represent the intended direction of the project and should not be interpreted as fully implemented functionality.

| Capability | Description |
|---|---|
| Multi-account management | Maintain balances across multiple bank accounts and cash wallets |
| Payment method identification | Classify transactions as UPI, debit card, credit card, cash or bank transfer |
| Account-linked transactions | Associate each transaction with its respective financial account |
| Receipt management | Attach bills and receipts to financial transactions |
| High-value reminders | Prompt users to attach receipts when transactions exceed configured thresholds |
| Financial dashboards | Visualise expenditure, income and account balances |
| Spending analytics | Understand category-wise and month-on-month spending |
| Budget management | Set and monitor personal budgets |
| Conversational queries | Ask questions about recorded financial activity |
| Multilingual support | Enable natural financial interactions in multiple languages |

### Privacy-First Account Management

An important part of TrakFin's intended architecture is allowing users to manually register financial accounts and enter their balances.

Users should not need to provide banking passwords, PINs or internet banking credentials to maintain their financial records.

Transactions will be associated with manually configured accounts, with balances calculated from recorded financial activity.

These balances will represent user-maintained records rather than automatically verified live bank balances.

---

## Technical Architecture

TrakFin currently follows a cross-platform mobile architecture with a dedicated backend service.

### Technology Stack

| Layer | Technology |
|---|---|
| Mobile application | Flutter |
| Programming language | Dart |
| Backend framework | Python FastAPI |
| Backend language | Python |
| Local persistence | Isar (community edition) |
| Cloud database | MongoDB |
| Sign-in | Firebase Authentication |
| API communication | REST |
| iOS integration | Native iOS / WidgetKit integration |

### High-Level Architecture

```mermaid
flowchart TD
    A[User] --> B[Flutter Mobile Application]

    B --> C[Voice Capture]
    B --> D[Manual Interaction]

    C --> E[Voice Processing API]
    D --> F[Transaction Management]

    E --> G[AI Transaction Processing]
    G --> H[Structured Transaction Data]

    H --> I[Backend Services]
    F --> I

    I --> J[Local Persistence - Isar]
    I --> K[Transaction Synchronisation]

    K --> L[Financial Records]
```

The diagram represents the conceptual processing architecture. Individual components and their deployment boundaries will evolve as development progresses.

### Repository Structure

```text
TrakFin/
│
├── backend/
│   ├── main.py
│   ├── requirements.txt
│   └── ...
│
├── voice_expense_app/
│   ├── lib/
│   │   ├── services/
│   │   ├── ...
│   │
│   ├── android/
│   ├── ios/
│   ├── pubspec.yaml
│   └── ...
│
├── .gitignore
├── DEVELOPER_GUIDE.md
└── README.md
```

---

## Getting Started

### Prerequisites

Install the following development tools:

- Flutter SDK
- Dart SDK
- Python 3
- pip
- Xcode (for iOS development)
- Android Studio (for Android development)
- Git

### 1. Clone the Repository

```bash
git clone https://github.com/YashvardhanPawar20/TrakFin.git

cd TrakFin
```

### 2. Set Up the Backend

Navigate to the backend directory:

```bash
cd backend
```

Create a Python virtual environment:

```bash
python3 -m venv venv
```

Activate the environment.

macOS / Linux:

```bash
source venv/bin/activate
```

Windows:

```bash
venv\Scripts\activate
```

Install dependencies:

```bash
pip install -r requirements.txt
```

Copy `.env.example` to `.env` and fill in the MongoDB address and Gemini key. Save the Firebase service account key as `firebase_key.json`.

Start the FastAPI server:

```bash
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

The backend will be available at:

`http://127.0.0.1:8000`

Check the health endpoint:

```bash
curl http://127.0.0.1:8000/health
```

### 3. Set Up the Flutter Application

Open another terminal:

```bash
cd TrakFin/voice_expense_app
```

Install Flutter dependencies:

```bash
flutter pub get
```

Check available devices:

```bash
flutter devices
```

Run the application:

```bash
flutter run
```

### 4. Configure API Connectivity

For an iOS simulator, the local backend can be accessed through:

```text
http://127.0.0.1:8000
```

For an Android phone on a USB cable, run `adb reverse tcp:8000 tcp:8000` and keep the default address.

For any other device, pass the address when building:

```bash
flutter run --dart-define=API_URL=http://YOUR_COMPUTER_IP:8000
```

For production deployment, use a properly secured HTTPS endpoint.

---

## Testing and Development

TrakFin includes development workflows for testing voice capture, transaction processing, offline synchronisation and mobile integrations.

### Test Voice Capture

Start the backend and mobile application.

A sample API request:

```bash
curl -X POST "http://127.0.0.1:8000/capture/voice" \
  -H "Authorization: Bearer $ID_TOKEN" \
  -F "client_id=$(uuidgen)" \
  -F "created_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  -F "file=@test_audio.m4a"
```

`ID_TOKEN` is a signed-in user's Firebase ID token.

### Test Offline Functionality

1. Launch the mobile application.
2. Enable airplane mode.
3. Record a transaction.
4. Verify that the transaction is persisted locally.
5. Restore network connectivity.
6. Verify the pending synchronisation workflow.

### Test Income Transactions

Try conversational inputs such as:

```text
Received salary 50000 in HDFC
```

```text
Got 500 from Rahul in cash
```

```text
Received refund of 200 from Amazon
```

Verify the resulting transaction type and balance handling.

### Build for iOS

```bash
flutter build ios --release
```

### Build for Android

Generate an APK:

```bash
flutter build apk --release
```

Generate an Android App Bundle:

```bash
flutter build appbundle --release
```

For additional development and debugging instructions, refer to [DEVELOPER_GUIDE.md](DEVELOPER_GUIDE.md).

---

## Development Philosophy

TrakFin is being built around four primary principles:

**1. Simplicity**

Financial tracking should require minimal effort. Users should be able to record transactions naturally without navigating complicated interfaces.

**2. Intelligence**

AI should handle repetitive transaction extraction, classification and organisation tasks.

**3. Reliability**

Financial records must remain consistent, accessible and accurately maintained, including during temporary network interruptions.

**4. Privacy**

Users should retain control over their financial information. The product is designed to minimise the need for sensitive banking credentials and unnecessary data collection.

---

## Open-Source Development

TrakFin is being developed with the intention of building a collaborative open-source project.

Contributions in the following areas will be valuable:

- Flutter development.
- Python and FastAPI backend development.
- Conversational AI and NLP.
- Transaction categorisation.
- Offline-first mobile architecture.
- Android and iOS integrations.
- Testing and documentation.

Contribution guidelines and licensing information will be published as the repository's open-source governance is established.

### Future Contribution Workflow

1. Fork the repository.
2. Create a feature branch.
3. Implement and test your changes.
4. Submit a pull request with a clear description.
5. Participate in the code review process.

---

## Project Status

**Current stage: Active Development**

TrakFin is an evolving software project with an existing Flutter and FastAPI foundation.

Development is ongoing, and additional capabilities are being progressively designed and implemented.

The roadmap focuses on improving the reliability of voice-based transaction capture, expanding financial account management, strengthening transaction intelligence and delivering a comprehensive personal finance experience.

---

## Connect

**Project:** TrakFin

**Developer:** [Yashvardhan Pawar](https://github.com/YashvardhanPawar20)

**GitHub Repository:** https://github.com/YashvardhanPawar20/TrakFin

---

<p align="center">
  <strong>TrakFin — Your finances, just a conversation away.</strong>
</p>


## License

Copyright (c) 2026 Yashvardhan Pawar

TrakFin is licensed under the MIT License.

You are free to use, copy, modify, merge, publish, distribute, sublicense and/or sell copies of the software, subject to the conditions of the MIT License.

See the [LICENSE](LICENSE) file for the complete licence terms.
