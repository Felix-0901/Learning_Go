# 技術文件

說明 LearningGO 2.0 的架構、資料格式、主要設計選擇與取捨。操作方式與平台支援請看 [README](README.md)。

- [架構](#架構)
- [資料與儲存](#資料與儲存)
- [專注計時](#專注計時)
- [提醒與通知](#提醒與通知)
- [語音筆記](#語音筆記)
- [影像強化](#影像強化)
- [介面設計](#介面設計)
- [測試與 CI](#測試與-ci)
- [設計取捨](#設計取捨)
- [已知限制](#已知限制)

## 架構

```mermaid
flowchart TB
  main[main.dart] --> deps[AppDependencies]
  deps --> tasks[TasksController]
  deps --> timer[TimerController]
  deps --> settings[SettingsController]
  deps --> voice[VoiceNotes／Recorder／Transcription]
  deps --> image[ImageToolController]
  tasks & timer & settings --> coord[ReminderCoordinator] --> sched[ReminderScheduler]
  tasks & timer & settings & voice --> store[JsonStore] --> kv[(SharedPreferences)]
  sched --> ng[NotificationGateway]
  voice --> se[SpeechEngine] & ac[AudioCapture] & ap[AudioPlayback]
  image --> em[EnhancementModel] & is[ImageSourceGateway]
  subgraph 平台邊界
    ng & se & ac & ap & em & is
  end
```

每個功能放在 `lib/features/<功能>/`，依需要分成：

| 資料夾 | 內容 | 可以依賴 |
|---|---|---|
| `domain/` | 純 Dart 的模型、演算法與平台介面 | `core/` 與其他功能的 `domain/` |
| `data/` | 介面的實作：外掛、檔案、模型 | `domain/` 與外掛 |
| `state/` | `ChangeNotifier`，持有狀態與流程 | `domain/`、`JsonStore`；影像工具另外用到 `data/` 的編解碼與影像庫 |
| `pages/`、`widgets/` | 畫面 | `state/` 與 `core/` |

`AppDependencies` 是唯一的組裝點：建立所有物件並以建構子注入，沒有單例。測試以假的平台實作與可撥動的時鐘組出同一套物件，因此能在一般的 `flutter test` 裡跑完整流程。

狀態以 `provider` 提供。計時器每秒的走動另外由 `TimerController.ticks` 發出，只有顯示秒數的元件會重繪。

原生外掛都藏在介面後面。`whisper_ggml` 依賴 `dart:ffi`，網頁無法編譯，由 `speech_engine_factory.dart` 的條件式匯入換成不支援的替代實作；其餘在執行時依平台選擇。

## 資料與儲存

資料以 JSON 字串存在 `SharedPreferences`，鍵名與欄位自第一版沿用，升級後原地可讀。

| 鍵 | 內容 |
|---|---|
| `todos` | 待辦：`id`、`title`、`desc`、`due`、`doneAt` |
| `homeworks` | 作業：另有 `content`、`hasDueTime`、`reminderType`、`reminderAt`、`color` |
| `timerDaily` | 每日紀錄：`date`、`seconds`、`sessions[{start, end}]` |
| `cfg` | `todayGoalSeconds`、`lastTimerMode`、`lastCountdownSeconds` |
| `activeSession` | 進行中的計時：`mode`、`targetSeconds`、`segments[{start, end}]` |
| `audioFiles` | 語音筆記：`id`、`name`、`path`、`createdAt`、`durationMs`、`transcript` |
| `settings`、`voiceSettings` | 外觀、每日提醒、轉寫語言 |

2.0 新增的欄位都是選填。容易誤解的幾點：

- `due` 在沒有 `hasDueTime` 時只代表日期，截止時刻是**當天結束**。舊版選日期會存成 00:00，也會夾帶建立當下的時分，兩者都不能當成時間使用。
- `reminderType` 存的是舊版的英文選項文字（例如 `1 day before (9am)`），由 `ReminderRule.wireName` 對應，不能更動。
- `path` 只存檔名。iOS 每次更新都會換容器路徑，絕對路徑會失效；讀到舊的絕對路徑時只取檔名。

**容錯。** `JsonStore` 逐筆解碼，壞掉的那一筆略過，並把整份原始內容另存到 `<鍵>.corrupt`，避免下次儲存把還救得回來的資料蓋掉。寫入失敗會在畫面上告知。

**檔案。** 錄音在 `Documents/audios/`，影像在 `originals/` 與 `processed/`。影像庫以檔案系統為準，不另外維護索引：原圖 `img_<時間>.<副檔名>`、結果 `img_<時間>__<風格>.jpg`，雙底線前相同即為一組。

**備份。** 匯出 `todos`、`homeworks`、`timerDaily`、`cfg`、`settings`。匯入時先驗證每一筆，任何一筆讀不懂就整份拒絕，不會只還原一半。

## 專注計時

```mermaid
stateDiagram-v2
  [*] --> 待命
  待命 --> 計時中: 開始
  計時中 --> 暫停: 暫停
  暫停 --> 計時中: 繼續
  計時中 --> 已完成: 倒數到期
  計時中 --> 待命: 結束並記錄／放棄
  暫停 --> 待命: 結束並記錄／放棄
  已完成 --> 待命: 確認
  [*] --> 待確認: 開啟時發現碼錶連續跑超過六小時
  待確認 --> 待命: 選擇保留多少
```

`FocusSession` 只記錄每次開始與暫停的**時刻**，經過的秒數永遠由時鐘推算，沒有累加的計數器。因此：

- 進入背景、被系統回收或重新開機都不影響結果，也不需要背景服務或定時存檔。
- 倒數以目標為上限。手機在背景放了三小時，仍然只記 25 分鐘。
- 結束時 `sliceByDay` 依午夜把每一段切開，跨日的時間分別記到兩天；結束在午夜寫成 `24:00`。
- 暫停會拆成兩段，休息時間不會出現在時段圖上。
- 不滿一分鐘的片段計入總秒數，但在時間軸上沒有寬度，不另外記錄。

舊版的 `activeSession` 每分鐘就把部分秒數寫進當日紀錄，`LegacyActiveSession` 只帶入還沒入帳的部分。

## 提醒與通知

排程採宣告式：`ReminderPlan.build` 由任務、計時與設定算出「此刻應該有哪些通知」，`ReminderScheduler` 與上次套用的結果比對，只處理差異。新增、改期、完成、刪除都走同一條路，不會有漏掉取消的情況。

- 啟動時先清掉所有待送排程再重排，舊版留下的通知一併處理。
- 回到前景時重新確認授權與時區。
- 已到時間的通知不取消。倒數在背景到期時，App 結算與系統送出幾乎同時發生，取消會把使用者正要收到的那一則收回。
- iOS 每個 App 最多 64 則待送通知，作業提醒取最近的 56 則。
- 授權延後到第一次設定提醒或倒數時才詢問。
- 計時結束使用 Android 精確鬧鐘；Android 14 起預設不給權限，未授權時退回允許誤差的排程，提醒頁會說明並提供授權入口。

## 語音筆記

錄音為單聲道 AAC 64 kbps，停止後自動存成筆記。轉寫使用 whisper.cpp 的 `base` 多語言模型。

模型安裝由 `WhisperModelStore` 負責：

1. 裝置上的檔案大小與 ggml 識別碼都正確，就直接使用。
2. 否則從安裝檔複製。沒有拉取 Git LFS 就建置時，內建的會是一百多位元組的指標檔，檢查不過就跳過。
3. 仍然沒有，徵求使用者同意後下載，可取消，完成後核對 SHA-256。

寫入都先到 `.part` 檔，確認完整才更名，中途失敗不會留下看似可用的檔案。

選擇中文時以一句繁體中文作為起始提示，引導 Whisper 輸出繁體；各段獨立解碼（`maxContext: 0`），避免長錄音裡同一句話不斷重複。失敗與「沒有偵測到語音」是兩種不同的結果，不會混在一起。

## 影像強化

### 模型

四個模型都是純卷積的殘差網路（輸出 = 輸入 + 殘差），固定輸入 `1×3×224×224`。以測試影像觀察到的行為：

| 風格 | 參數量 | 行為 |
|---|---:|---|
| 保守 | 2.44 M | 幾乎保留原貌，邊緣略為銳利 |
| 次保守 | 2.99 M | 降低亮度，色調偏黃 |
| 中等 | 1.43 M | 輕微提高清晰度，明暗大致不變 |
| 激進 | 0.83 M | 大幅提亮；正常曝光的照片會過曝 |

因此平均亮度低於 70（0–255）的照片預設「激進」，其餘預設「中等」。

### 為什麼不直接放大模型輸出

舊流程把照片壓成 224×224 推論，再把結果放大，細節全部遺失。以原解析度逐塊推論能得到理想結果，但每塊約需 1 秒（四核心電腦），一張 1200 萬像素的照片要切成 460 塊以上，手機上不可行。

現在的做法是 fast guided filter：

```mermaid
flowchart LR
  P[原圖] -->|縮小| G[200×200]
  G -->|鏡射補邊 12| M[ONNX 模型]
  M -->|裁回| T[200×200 結果]
  G & T --> F["每個位置擬合 結果 ≈ a × 原圖 + b"]
  F -->|a、b 放大| A[套用到原圖]
  P --> A --> O[原解析度輸出]
```

色調與明暗來自模型，細節來自原圖，推論仍然只有一次。以逐塊推論為基準，三張測試影像乘四個模型的平均：

| 方法 | PSNR | SSIM |
|---|---:|---:|
| 舊：直接放大 | 25.0 dB | 0.782 |
| 新：guided filter | **33.3 dB** | **0.955** |

可用 `python tool/evaluate_enhancement.py` 重現。差距最大的是「激進」處理正常曝光的人像（21.5 dB），因為模型在那裡本來就會大量過曝。

### 其他細節

- 解碼使用平台解碼器，支援 HEIC 並套用 EXIF 方向；縮放、套用與編碼在背景 isolate。
- 強度調整等同於把結果以該透明度疊在原圖上，預覽不必重新運算；存檔時才以完整解析度套用。
- 輸出為 JPEG 品質 95，最長邊上限 4096。

## 介面設計

- 顏色依用途命名，定義在 `AppPalette`：讀書時間綠、待辦藍綠、作業橘、達標金，藍色只用在可以操作的元件。明暗兩組各自挑選，文字對比皆達 4.5:1。
- 間距落在 4／8 的格線；頁面留白在手機為 16、寬螢幕為 24。圖示按鈕與勾選框的觸控範圍大於圖形，以位移讓圖形本身對齊留白。
- 版面依可用寬度分級：小於 600 為底部導覽，600 以上為側邊導覽，960 以上展開文字；首頁內容寬度達 760 改為兩欄。
- 圖表以元件自繪，每根長條都有語意標籤，並提供表格檢視。

## 測試與 CI

| 範圍 | 內容 |
|---|---|
| 運算 | 計時切日、舊資料轉換、統計、提醒時間換算、影像縮放與 guided filter |
| 狀態 | 儲存容錯、模型安裝與下載（本機 HTTP 伺服器）、錄音中斷、轉寫失敗與重試 |
| 畫面 | 完整流程；四種尺寸乘兩種字級的所有頁面不溢位；觸控目標、標籤與文字對比 |
| 整合 | 在 Linux 桌面版載入四個真正的 ONNX 模型，從選圖跑到存檔 |

CI（`.github/workflows/ci.yml`）只有讀取權限，不拉取 Git LFS。

## 設計取捨

**保留 SharedPreferences，沒有改用資料庫。** 資料量小（一年約數十 KB），每次整份讀寫沒有負擔，而且舊資料原地可用。代價是沒有查詢能力，也無法跨裝置同步；要加入同步時應改用資料庫，`KeyValueStore` 是替換點。

**保留 provider。** 現有規模用 `ChangeNotifier` 加建構子注入就足夠，換框架不會解決實際問題。

**模型仍打包進安裝檔。** 離線即可使用，代價是安裝檔多出約 141 MB。不想打包時移除 `pubspec.yaml` 的資產即可，App 會改成詢問下載。

**圖表不用套件。** 只需要長條圖與時間軸，自繪約四百行，換得完整的語意標籤與樣式控制。

**`applicationId` 仍是 `com.example.learning_go`。** 更改會讓系統視為另一個 App，既有資料不會帶過去。上架前必須更換，屆時可用「匯出備份」搬移資料。

## 已知限制

- 轉寫在錄音結束後進行，不是即時字幕。`base` 模型對專有名詞與多人交談的辨識有限。
- App 被系統關閉時，錄音會中斷；沒有實作背景錄音服務。
- 影像強化的結果受模型限制，「激進」用在正常曝光的照片會過曝。
- 提醒與計時依裝置時鐘，手動調整系統時間會影響紀錄。
- 介面只有繁體中文。
- Git 歷史裡留有約 100 MB 早期誤加入的建置產物，完整 clone 較慢；可用 `git clone --depth 1`。
