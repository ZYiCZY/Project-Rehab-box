# 單一家庭的七日摘要服務

每個獨立服務與資料庫只對應一位長者。僅在取得同意後使用。使用 Node 24，執行 `node --test server/relay.test.mjs` 驗證。測試用模擬 Gemini。

1. 在主機秘密管理設定 APP_ORIGIN 為允許的來源（例如 https://zyiczy.github.io）。分別執行兩次 `openssl rand -hex 32` 產生 WRITE_TOKEN、READ_TOKEN，前者限提供給上傳者，後者給指定家人或中心。分開安全傳遞，撤權時更換並重新啟動。
2. 設定 DB_PATH 為網站目錄外的私人 SQLite 路徑。選用 GEMINI_API_KEY 只存伺服器。以非特權帳號執行 `node server/relay.mjs`，預設 127.0.0.1:8787。前置 HTTPS 反向代理，限制頻率、請求大小，禁記 Authorization 和內容。勿把資料庫或權杖放進版本控制。
3. 以 `flutter build web --base-href /Project-Rehab-box/ --dart-define=WEEKLY_RELAY=https://你的服務網域` 建置，網址結尾不加斜線。未設定只提供本機複製。
4. 家人頁 → 週報或據點紀錄 → 分享摘要。雙方手動更新或讀取，沒有自動背景同步。每次更新覆蓋上一份。僅七日參與天數和七類活動次數。遠端資料會保留到被取代或上傳者按刪除。刪除本機帳號前需另刪遠端摘要。
5. 只有主動選 AI 草稿時才傳統計數字給 Google。未設定金鑰或供應商失敗，仍可使用本機週報。此服務未提供照片、語音上傳或多人機構管理。
