# Phone Drop

一個簡單、輕量的 macOS 小工具：把檔案或資料夾拖進視窗，就會透過 `adb push` 傳到 Android 手機。

適合想快速把 APK、照片、文件、資料夾丟到 Android 裝置，但不想每次都打 ADB 指令的人。

![Phone Drop screenshot](./Screenshot.png)

## 功能特色

- 拖曳檔案或資料夾即可傳送到 Android 手機
- 也可以按「選擇檔案…」從 Finder 選取
- 可自訂手機上的目的地路徑
- 內建 ADB / 裝置連線檢查
- 顯示傳輸 log，方便確認成功或排查問題
- 原生 macOS App，使用 Swift + Cocoa 撰寫
- 不需要額外後端服務，不會經過網路傳輸

## 預設傳送位置

Phone Drop 預設會把檔案傳到 Android 手機的：

```text
/sdcard/Download/PhoneDrop
```

你也可以在視窗中的目的地欄位改成其他路徑，例如：

```text
/sdcard/Documents
/sdcard/Download
```

## 系統需求

- macOS
- Swift compiler / Xcode Command Line Tools
- Android Platform Tools (`adb`)
- 一台已開啟 USB 偵錯的 Android 裝置

## 安裝 ADB

如果你的 Mac 還沒有 `adb`，可以用 Homebrew 安裝：

```bash
brew install android-platform-tools
```

安裝後可確認是否成功：

```bash
adb version
```

Phone Drop 目前會嘗試從以下位置尋找 `adb`：

```text
/opt/homebrew/bin/adb
/usr/local/bin/adb
~/Library/Android/sdk/platform-tools/adb
```

## 使用方式

1. 在 Android 手機上開啟「開發人員選項」。
2. 啟用「USB 偵錯」。
3. 用 USB 線把手機接到 Mac。
4. 手機跳出 USB 偵錯授權提示時，點選「允許」。
5. 下載或 clone 這個專案：

   ```bash
   git clone https://github.com/your-name/phone-drop.git
   cd phone-drop
   ```

6. 執行 App：

   ```bash
   ./run.sh
   ```

7. 把檔案或資料夾拖進 Phone Drop 視窗，或按「選擇檔案…」。

## 從原始碼建置

Phone Drop 不依賴 Swift Package Manager，直接用 `swiftc` 編譯 Cocoa App：

```bash
./build.sh
```

建置完成後會產生：

```text
bin/PhoneDrop
```

也可以直接執行：

```bash
./bin/PhoneDrop
```

## 常見問題

### 顯示「找不到 adb」

請先安裝 Android Platform Tools：

```bash
brew install android-platform-tools
```

如果你是用 Android Studio 安裝 SDK，請確認 `adb` 位於：

```text
~/Library/Android/sdk/platform-tools/adb
```

### 顯示「尚未偵測到手機」

可以嘗試：

- 確認手機已開啟 USB 偵錯
- 重新插拔 USB 線
- 換一條支援資料傳輸的 USB 線
- 確認手機 USB 模式不是「僅充電」
- 執行 `adb devices` 查看裝置狀態

### 顯示「手機尚未授權」

請看手機螢幕，允許「USB 偵錯」授權。

如果沒有跳出授權視窗，可以試試：

```bash
adb kill-server
adb start-server
adb devices
```

然後重新插拔手機。

### 連接多台 Android 裝置

目前建議一次只連接一台裝置，避免 `adb push` 的目標裝置不明確。

## 專案結構

```text
phone-drop/
├── Sources/
│   ├── PhoneDrop.swift   # 主要 UI、拖曳處理與 ADB 操作
│   └── main.swift        # App 進入點
├── build.sh              # 編譯腳本
├── run.sh                # 建置並執行
├── Screenshot.png        # 應用截圖
└── README.md
```

## 開發

修改 `Sources/PhoneDrop.swift` 後，可以直接執行：

```bash
./run.sh
```

如果 binary 不存在，或原始碼比 binary 新，`run.sh` 會自動重新編譯。

## 貢獻

歡迎 issue、pull request 或任何改善建議。

可以協助的方向包含：

- 支援選擇多台 ADB 裝置
- 打包成 `.app` 或 release artifact
- 支援記住上次目的地路徑
- 改善傳輸進度顯示
- 增加更多錯誤提示與本地化

## 授權

請在開源前加入你想使用的授權條款，例如 MIT、Apache-2.0 或 GPL。

如果你不確定要選哪一種，可以參考 <https://choosealicense.com/>。

# phone-drop
