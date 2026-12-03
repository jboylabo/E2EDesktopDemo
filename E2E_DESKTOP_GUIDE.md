---
title: SwiftUI macOS アプリの E2E テストを `e2e` と `@e2e-dev/desktop` でローカル完結にする導入ガイド
emoji: "🖥️"
type: "tech"
topics: ["swiftui", "macos", "e2e", "npm", "testing"]
published: false
---

# SwiftUI macOS アプリの E2E テストを `e2e` と `@e2e-dev/desktop` でローカル完結にする導入ガイド

macOS 向けのネイティブアプリの E2E（End-to-End）テストは、これまで専用のシミュレーターやエンジン、メモリ負荷の高いツールが必要になりがちでした。今回は、Rust 製の軽量なネイティブドライバーを内蔵するテストフレームワーク **`e2e`** と、そのデスクトップエンジン **`@e2e-dev/desktop`** を使い、完全にローカル・バックグラウンドで動作する SwiftUI macOS アプリのテストスイートを構築する手順を解説します。

この記事では、ローカルで完結する「Webhook & Event Inspector」というデモアプリを例に挙げ、導入からビルド、アクセシビリティ対応、テスト実行までをまとめます。

> **Note**
> `@e2e-dev/desktop` は現在 **実験的（experimental）** な機能です。API や挙動が今後変更される可能性があるため、`package.json` ではバージョンを確実にピン留め（`^` を外す）しておくことをおすすめします。

---

## 1. 前提条件と `@e2e-dev/desktop` の動作仕組み

### 前提条件
- **macOS 13 以降**
- **Node.js** `v24.x` または `v26.x` 系を推奨（公式の要件としては `^22.22.3` または `>=24.8.0` を満たすもの）
- **Xcode**（SwiftUI アプリのビルドに使用）
- **macOS のプライバシー権限**: テストを実行するターミナルや IDE に対して以下の権限を付与する必要があります。
  - **アクセシビリティ**（アプリの UI ツリーを読み取り、ボタン等を操作するため）
  - **画面収録 / Screen Recording**（テスト失敗時のスクリーンショット・トレースに必要）

### `@e2e-dev/desktop` の動作仕組み
- macOS の **アクセシビリティ API（AX API）** を利用し、アプリをバックグラウンドで起動・制御します。
- `getByTestId` や `getByRole` といったセレクタは、アクセシビリティツリー上の要素を参照します。
- 物理的なマウスやキーボードを使わないため、ユーザーの操作中の画面フォーカスを奪いません。
- 各テストの終了時に起動したアプリプロセスを自動的にクリーンアップ（終了）します。

---

## 2. npm パッケージのインストール

プロジェクトのルートディレクトリに `e2e` と `@e2e-dev/desktop` を導入します。

```bash
# e2e とデスクトップエンジンをインストール
npm install --save-dev e2e @e2e-dev/desktop
```

インストールが完了すると、`@e2e-dev/desktop-darwin-arm64`（または `x64`）のネイティブドライバーが自動的にダウンロードされます。Rust ツールチェーンのインストールは不要です。

### `package.json` の設定（推奨）
npm scripts に、SwiftUI アプリのビルドと E2E テスト実行コマンドを追加しておきます。また、`@e2e-dev/desktop` は experimental のため、バージョンを固定しておきましょう。

```json
{
  "scripts": {
    "build:app": "xcodebuild -project E2EDesktopDemo.xcodeproj -scheme E2EDesktopDemo -configuration Debug -derivedDataPath build build",
    "doctor": "e2e doctor",
    "test:e2e": "e2e run",
    "test:e2e:headed": "e2e run --headed"
  },
  "devDependencies": {
    "@e2e-dev/desktop": "0.1.1",
    "e2e": "^0.26.1"
  }
}
```

---

## 3. SwiftUI アプリのビルドと `e2e.config.ts` の設定

### 3-1. `.app` バンドルのビルド
E2E テストは、Xcode でビルドされた `.app` バンドルを直接起動します。再現性のあるパスに出力するため、`xcodebuild` コマンドに `-derivedDataPath build` を指定します。

```bash
npm run build:app
# または直接実行:
# xcodebuild -project E2EDesktopDemo.xcodeproj -scheme E2EDesktopDemo -configuration Debug -derivedDataPath build build
```

これにより、プロジェクトルートの `build/Build/Products/Debug/` にアプリが出力されます。

### 3-2. `e2e.config.ts` の作成
プロジェクトルートに `e2e.config.ts` を作成し、`targets` に `mac` を指定します。`app.appPath` に先ほどビルドした `.app` のパスを指定してください。

```ts
// e2e.config.ts
import type { E2EConfig } from 'e2e';
import { desktop } from '@e2e-dev/desktop';

export default {
  targets: [
    {
      name: 'mac',
      engine: desktop(),
      app: {
        appPath: 'build/Build/Products/Debug/E2EDesktopDemo.app',
      },
    },
  ],
} satisfies E2EConfig;
```

### 3-3. `npx e2e doctor` で環境チェック
設定が完了したら、`npx e2e doctor` を実行して、ネイティブドライバーと macOS の権限（Accessibility / Screen Recording）、および `.app` バンドルパスが正しいかを確認します。

```bash
npx e2e doctor
```

【実行結果イメージ】
```text
✓ node              Node.js 26.5.0 (v24.x / v26.x 系が推奨)
✓ config            e2e.config.ts · targets: mac (desktop)
✓ desktop-driver    [mac] desktop driver 0.1.1
✓ accessibility     [mac] Accessibility permission granted
! screen-recording  [mac] Screenshots need Screen Recording
✓ app-path          [mac] .../build/Build/Products/Debug/E2EDesktopDemo.app
- model             [default] no model configured
```

※ `screen-recording` が `!`（警告）の場合、テストは実行できますが、失敗時のスクリーンショットが取得できません。「システム設定 > プライバシーとセキュリティ > 画面収録」で実行中のターミナル（Terminal.app など）を許可してください。

---

## 4. SwiftUI アプリのアクセシビリティ対応

`@e2e-dev/desktop` は、SwiftUI で指定したアクセシビリティ属性を使って要素を特定します。

- `getByTestId` → `.accessibilityIdentifier("...")`
- `getByRole` / `getByText` → ボタンやメニューのタイトル、または `.accessibilityLabel("...")`

デモアプリ（`E2EDesktopDemo/ContentView.swift`）の主要な要素には、以下のように識別子を付与しています。

```swift
// E2EDesktopDemo/ContentView.swift

// 1. ボタンに明示的なラベルと識別子を付ける
Button("Simulate Event") {
    store.simulateEvent()
}
.accessibilityIdentifier("simulate-event-button")

Button("Settings…") {
    openWindow(id: "settings")
}
.accessibilityLabel("Settings…")
.accessibilityIdentifier("open-settings-button")

// 2. 検索フィールド（getByRole('textbox', 'Search events') で探せるように）
TextField("Search events", text: $store.searchQuery)
    .accessibilityLabel("Search events")
    .accessibilityIdentifier("search-events-input")

// 3. カウンターや結果表示に識別子を付ける
Text(store.summaryText) // "Showing 4 of 4 events"
    .accessibilityIdentifier("event-count-summary")

// 4. リストの行にも識別子を付ける（行ごとのクリックや状態確認用）
Button {
    store.selectedEventID = event.id
} label: {
    // ... row UI ...
}
.accessibilityIdentifier("event-row-\(event.id)")
```

### SwiftUI コンポーネントのロール（Role）対応
テストで `screen.getByRole('button', ...)` や `screen.getByRole('textbox', ...)` を使う際、SwiftUI の以下のコンポーネントがそのまま AX ロールとして認識されます。

| SwiftUI 要素 | E2E 上のロール | 例 |
| --- | --- | --- |
| `Button` | `button` | `getByRole('button', 'Simulate Event')` |
| `TextField` / `SecureField` | `textbox` | `getByRole('textbox', 'Search events')` |
| `Picker`（radioGroup / menu） | `radio` / `combobox` | `getByRole('radio', '100%')` |
| `Toggle`（checkbox） | `checkbox` | `getByRole('checkbox', 'Include Trace Metadata')` |
| テキストラベル等 | `text` | `getByText('Some text')` |

> **Tips**
> `getByPlaceholder`（プレースホルダーのテキストで検索）は macOS では**サポートされていません**。プレースホルダーが設定された入力欄は、macOS 側がその文字列を「名前」として認識するため、`getByRole('textbox', 'Search events')` または `getByLabel('Search events')` を使用してください。

---

## 5. `tests/inspector.e2e.ts` の作成

`tests/` ディレクトリに `inspector.e2e.ts` を作成します。`test` と `beforeEach` は `@e2e-dev/desktop` から、`expect` は `e2e` からインポートします。

```ts
// tests/inspector.e2e.ts
import { beforeEach, describe, test } from '@e2e-dev/desktop';
import { expect } from 'e2e';

describe('Webhook & Event Inspector', () => {
  // 各テストの開始前にアプリを起動（バックグラウンド）
  beforeEach(async ({ app }) => {
    await app.open();
  });

  test('simulates a new event and selects it in the detail pane', async ({ screen }) => {
    // ボタンをタップしてイベントを生成
    await screen.getByRole('button', 'Simulate Event').tap();

    // getByTestId で識別子を指定してアサート
    await expect(screen.getByTestId('event-count-summary')).toHaveText('Showing 4 of 4 events');
    await expect(screen.getByTestId('detail-event-id')).toHaveText('evt-1004');
    await expect(screen.getByTestId('detail-event-status')).toHaveText('200 OK');
    await expect(screen.getByTestId('last-action-status')).toHaveText('Simulated evt-1004 (200 OK)');
  });

  test('filters events by sidebar channel selection', async ({ screen }) => {
    // サイドバーの「orders.events」ボタンをタップ
    await screen.getByRole('button', 'orders.events').tap();

    // 表示件数と行の数、内容を検証
    await expect(screen.getByTestId('event-count-summary')).toHaveText('Showing 1 of 3 events');
    await expect(screen.getByTestId('event-row-evt-1001')).toContainText('order.created');
  });

  test('filters events by search query matching payload content', async ({ screen }) => {
    // 検索フィールド（textbox）に値を入力
    await screen.getByRole('textbox', 'Search events').fill('card_declined');

    // 検索結果が絞り込まれていることを検証
    await expect(screen.getByTestId('event-count-summary')).toHaveText('Showing 1 of 3 events');
    await expect(screen.getByTestId('detail-event-id')).toHaveText('evt-1002');
  });
});
```

---

## 6. 別ウィンドウ（Settings 画面）の操作とウィンドウの切り替え

macOS アプリでは、メインウィンドウとは別に「設定ウィンドウ」を開くことがよくあります。`@e2e-dev/desktop` では `desktop` フィクスチャを使用して、ウィンドウの出現待機・アクティブ化・クローズを行います。

```ts
import { beforeEach, describe, test } from '@e2e-dev/desktop';
import { expect } from 'e2e';

describe('Webhook & Event Inspector', () => {
  // ... beforeEach(app.open()) など ...

  test('updates simulation behavior across windows via Settings', async ({ desktop, screen }) => {
    // 「Settings…」ボタンを押し、新しいウィンドウが開くのを待つ（この時点でアクティブになる）
    const settingsWindow = await desktop.waitForWindow(() =>
      screen.getByRole('button', 'Settings…').tap(),
    );

    // Settings ウィンドウ内のラジオボタンとチェックボックスを操作
    await screen.getByRole('radio', '100%').tap();
    await screen.getByRole('checkbox', 'Include Trace Metadata').check();

    // メインウィンドウをタイトルで探してアクティブにし、Settings ウィンドウを閉じる
    const mainWindow = await desktop.window({ title: 'Webhook & Event Inspector' });
    await mainWindow.activate();
    await settingsWindow.close();

    // メインウィンドウに戻って再度イベントを生成し、設定が反映されたか検証
    await screen.getByRole('button', 'Simulate Event').tap();

    await expect(screen.getByTestId('detail-event-status')).toHaveText('500 Error');
    await expect(screen.getByTestId('detail-event-payload')).toContainText('"traceId": "trc_evt-1004"');
  });
});
```

### ウィンドウ操作のポイント
- `desktop.waitForWindow(() => ...)`: 指定したアクション（例：設定ボタンを押す）によって新しいウィンドウが開くまで待機し、そのウィンドウを「アクティブ」にします。
- `desktop.window({ title: '...' })`: タイトル（文字列または正規表現）で既に開いているウィンドウを検索します。
- `mainWindow.activate()`: そのウィンドウを操作対象（アクティブ）にします。`screen` オブジェクトはアクティブなウィンドウのみを操作します。
- `settingsWindow.close()`: ウィンドウの「閉じる」ボタンを押して閉じます。

---

## 7. 実行と確認

準備が完了したら、以下のコマンドでテストを実行します。

```bash
# バックグラウンドで実行（Accessibility API 経由のため、ユーザー操作を妨げない）
npx e2e run
# または npm run test:e2e

# アプリを前面に表示しながら実行（デバッグや動画撮影用）
npx e2e run --headed
# または npm run test:e2e:headed

# 特定のテストファイルや行番号を指定して実行
npx e2e run tests/inspector.e2e.ts:80
```

### 実行結果イメージ
```text
 RUN  e2e v0.26.1 /Users/.../E2EDesktopDemo
      run ... · targets: mac

ℹ mac worker 0: desktop driver 0.1.1 on macOS
   ✓ |mac| tests/inspector.e2e.ts > Webhook & Event Inspector > simulates a new event and selects it in the detail pane 1.30s
   ✓ |mac| tests/inspector.e2e.ts > Webhook & Event Inspector > filters events by sidebar channel selection 930ms
   ✓ |mac| tests/inspector.e2e.ts > Webhook & Event Inspector > updates simulation behavior across windows via Settings 1.39s
 ✓ |mac| tests/inspector.e2e.ts (7 tests) 7.01s

 Test Files  1 passed (1)
      Tests  7 passed (7)
```

テスト実行中も、起動したアプリはバックグラウンドで動作し、テスト終了時に自動的に閉じられます。スクリーンショットやトレースファイルは `.e2e/` ディレクトリに出力されます。

---

## 8. 注意点・トラブルシューティング

### 1. 権限エラー
- `ACCESSIBILITY permission not granted` エラーが出る場合は、テストを実行しているターミナル（Terminal.app、iTerm2、VSCode など）に対して「システム設定 > プライバシーとセキュリティ > アクセシビリティ」で権限を付与してください。
- 同様に `Screen Recording` 権限がないと、スクリーンショットがキャプチャできず警告が出ます。

### 2. `app.open()` が失敗する
- `app.open()` は、エンジンが起動した過去のプロセスを自動で終了しますが、**ユーザーが手動で開いている同じ `.app` が既に実行中の場合は失敗**します。その場合は既存のプロセスを手動で終了（`⌘Q` など）させてから実行してください。

### 3. `.app` パスや署名の不一致
- `e2e.config.ts` の `app.appPath` に誤りがあるか、`.app` バンドルが中途半端にビルドされていると起動に失敗します。`npm run build:app` で再ビルドしてください。
- `app.bundleId` を併用している場合、`appPath` にあるアプリの `CFBundleIdentifier` と一致している必要があります。

### 4. 現在サポートされていない機能
- **メニューバー（Mac の画面上部のメニュー）** にはアクセスできません。アプリ内のコントロール（ボタン等）から設定を開くように UI を設計してください。
- **WebView 内のコンテンツ**（Electron アプリ、ブラウザウィンドウ）には対応していません。`@e2e-dev/web` や `@e2e-dev/electron` を使用してください。
- `app.clearState()`、`app.back()`、および `video: 'on'`（録画）は現在サポートされていません。

### 5. `.gitignore` の推奨設定
ビルド成果物とテスト出力は Git 管理から外してください。
```gitignore
# Xcode build output
build/
# e2e runner output and traces
.e2e/
# Node modules
node_modules/
```

---

## まとめ

- `e2e` と `@e2e-dev/desktop` を使えば、SwiftUI macOS アプリを、**Rust 製の軽量なネイティブドライバー経由でローカル・バックグラウンド完結**させた E2E テストが可能です。
- `.accessibilityIdentifier` と `.accessibilityLabel` を適切に付与するだけで、`getByTestId` / `getByRole` / `getByText` を用いた直感的なセレクタで UI 操作と検証ができます。
- メインウィンドウと設定ウィンドウの切り替えも、`desktop.waitForWindow` / `desktop.window` / `activate` / `close` を使えば、Web テストと変わらない感覚で実装できます。
- 現在は実験的機能ですが、`npm run build:app` → `npx e2e doctor` → `npx e2e run` の流れを整備しておけば、CI 等への応用も簡単です。

※ この記事は `E2EDesktopDemo` プロジェクト（`e2e: ^0.26.1`, `@e2e-dev/desktop: 0.1.1`）での動作確認をもとに作成しました。
