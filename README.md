<div align="center">

<img src="docs/brand/icon.svg" width="96" alt="LearningGO 圖示">

# LearningGO

每日任務、讀書計時、語音筆記與影像強化，放在同一個地方的讀書管理 App。

以 Flutter 開發，語音辨識與影像強化都在裝置上執行，資料不離開裝置。

</div>

| 今天 | 專注計時 | 統計 | 影像強化 |
|:---:|:---:|:---:|:---:|
| ![今天](docs/screenshots/today.png) | ![專注計時](docs/screenshots/timer.png) | ![統計](docs/screenshots/stats.png) | ![影像強化前後比較](docs/screenshots/image-compare.jpg) |

| 任務 | 語音筆記 | 選擇強化風格 | 深色模式 |
|:---:|:---:|:---:|:---:|
| ![任務](docs/screenshots/tasks.png) | ![語音筆記](docs/screenshots/voice-note.jpg) | ![選擇風格](docs/screenshots/image-styles.jpg) | ![深色模式](docs/screenshots/today-dark.png) |

平板與桌面改為側邊導覽與兩欄版面：

![平板版面](docs/screenshots/tablet.png)

> 截圖使用示範資料。語音與影像畫面取自 Linux 桌面版，其餘取自網頁版。

## 功能

**今天**：打開就看到離今日目標還差多久、今天要完成什麼，以及最近要交的作業。

**任務**：待辦與作業依逾期、今天、明天、七天內、之後分組。作業可以設定截止時間、標籤色與提醒；完成和刪除都能復原。

**專注計時**：碼錶或倒數。計時以時刻記錄，收起畫面、切到背景或重新開機都會繼續；倒數結束由系統通知。忘記關掉的計時，下次開啟會詢問要保留多少。

**統計**：週與月的每日專注時間、與上一期同天數的比較、連續天數、一天中的時段分布。圖表可切換成表格。

**語音筆記**：錄音或匯入音檔，用 Whisper 在裝置上轉成文字，逐字稿可以直接修改。錄完才開始轉寫，不是即時字幕。

**影像強化**：四種 ONNX 模型風格，左右滑動比較前後，調整強度後以原解析度輸出。

**提醒與備份**：每日讀書提醒、作業提醒；任務、紀錄與設定可匯出成 JSON 並還原。

## 平台支援

| | Android 7+ | iOS 16+ | macOS 14+ | Windows | Linux | 網頁 |
|---|:---:|:---:|:---:|:---:|:---:|:---:|
| 任務、計時、統計、備份 | ● | ● | ● | ● | ● | ● |
| 通知 | ● | ● | ● | – | – | – |
| 錄音與語音辨識 | ● | ● | ● | ● | ● | – |
| 影像強化 | ● | ● | ● | ● | ● | – |

這張表列的是程式支援的範圍，實際驗證過的平台請看[驗證狀況](#驗證狀況)。不支援的功能會在畫面上說明，不會出現按了沒反應的按鈕。

## 開始使用

需要 Flutter 3.47 以上（開發使用 3.50.4）。

```bash
git clone https://github.com/Felix-0901/Learning_Go.git
cd Learning_Go
git lfs pull          # 選用：把 141 MB 的語音模型打包進 App
flutter pub get
flutter run
```

沒有執行 `git lfs pull` 也能建置與使用，只是第一次轉寫時會詢問是否下載模型。

**以示範資料執行**，資料只在記憶體裡，不會碰到原本的紀錄：

```bash
flutter run -d chrome --dart-define=DEMO_DATA=true
```

**建置**

```bash
flutter build web --release
flutter build linux --release
flutter build apk --release --split-per-abi
flutter build ipa
```

Android 正式版目前沿用 debug 簽章，上架前要在 `android/app/build.gradle.kts` 換成自己的 keystore。

Linux 桌面版另需 `libgtk-3-dev libjson-glib-dev libasound2-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev`；執行時的錄音與轉檔使用 `pulseaudio-utils` 與 `ffmpeg`。

## 測試

```bash
flutter analyze
flutter test                                               # 單元、狀態與畫面測試
xvfb-run -a flutter test integration_test -d linux         # 載入真實 ONNX 模型跑完整流程
```

GitHub Actions 會在每次推送到 `main` 與每個 PR 執行格式檢查、靜態分析、測試、網頁、Android 與 iOS 建置，以及真實模型的整合測試。

### 驗證狀況

| 項目 | 狀況 |
|---|---|
| 靜態分析、150 項測試、網頁版與 Linux 版建置 | 已在開發環境執行通過 |
| 四個 ONNX 模型從選圖到存檔 | 已在 Linux 桌面版執行通過 |
| 播放錄音、模型缺少時的下載詢問 | 已在 Linux 桌面版以腳本操作確認 |
| Android | CI 建置正式版 APK；實機操作尚未驗證 |
| iOS | CI 建置（不簽章）；實機操作尚未驗證 |
| macOS、Windows | 設定已更新，尚未重新建置 |
| Whisper 實際轉寫、麥克風錄音、系統通知 | 流程有測試覆蓋，尚未以 2.0 版在實機確認 |

## 專案結構

```
lib/
  app/                組裝相依物件、主畫面與導覽、示範資料
  core/               設計 token、儲存、共用元件與工具
  features/
    today/            首頁
    tasks/            待辦與作業
    timer/            專注計時與每日紀錄
    stats/            統計
    reminders/        通知排程
    voice/            錄音、播放、轉寫
    image_tool/       影像強化與影像庫
    settings/         偏好設定與備份
integration_test/     需要原生執行環境的測試
tool/                 影像強化品質的評估腳本
```

架構、資料格式、演算法選擇與已知限制寫在 [TECHNICAL_DOCUMENTATION.md](TECHNICAL_DOCUMENTATION.md)。

## 從 1.x 升級

資料沿用同一份儲存，直接覆蓋安裝即可，任務、讀書紀錄、錄音與影像都會保留。需要留意：

- iOS 最低版本由 15.6 提高到 16，macOS 由 10.15 提高到 14（ONNX Runtime 的需求）。
- `ios/Podfile.lock` 已移除，第一次在 macOS 建置時會重新產生。
- 原本每天固定送出的「Daily check」通知已取消，改成可以自己開關與設定時間的每日提醒，預設關閉。

## 授權

本專案以 [MIT](LICENSE) 授權，著作權屬於 Felix 與 Eric Yang。
