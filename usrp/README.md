# USRP 雙發單收實驗（2901/B210 發射，2920 或 B210 接收）

程式使用 MATLAB R2026b 的 USRP 支援套件。離線預檢與實機擷取各自保存。以下先說明 2901 與 2920 的操作，後段保留雙 B210 的有線配置。

## 2901 與 2920 定時發送

本次實測在同一台 Windows 主機，以 UHD 控制 2901 雙路起送與 2920 擷取。請使用 [定時傳送程式、建置與量測指令](results/ota_20261208/timing/README.md#重現)。新擷取在預設值下會輸出導頻聯合判決的 BER。

## 使用 MATLAB 支援套件分機操作

1. 開兩個獨立 MATLAB 工作階段，將兩邊的 Current Folder 都設為本目錄。如果分用兩台電腦，兩邊要有同一版程式。發射端 2901 走 USB 3，接收端 2920 接電源與 Gigabit Ethernet。在各自的主機執行 `disp(struct2table(findsdru))`。記下 2901 的序號，以及 2920 的 IP 和序號。2920 預設 IP 為 `192.168.10.2`；若設備仍用預設值，可將直連該設備的專用網卡設為 `192.168.10.3/24`。在 RX 端執行 `findsdru('192.168.10.2',StatusOnly=false)`，確認平台為 `N200/N210/USRP2`、狀態為 `Success`。借用設備若已配置其他 IP，請使用實際值。[NI 預設位址](https://knowledge.ni.com/KnowledgeArticleDetails?id=kA03q000000YHIPCA4&l=en-US) · [MathWorks 設備查詢](https://www.mathworks.com/help/comm/usrpradio/ug/findsdru.html)
2. 天線量測時，2901 兩支發射天線接 RF 0 與 RF 1 各自的 TX1 RX1，2920 的接收天線接 RX2。三支天線都應適用於設定的 915 MHz；依實驗室核准的頻率與功率操作。標記位置、方向和距離，拍照留存。若做有線配置，依下方接線表在兩個 TX 各加 50 dB 衰減後進隔離式合成器，輸出接 2920 RX2。
3. 先運行 `b210_preflight` 驗證離線解碼。接著測一組 μ = 1。下例以天線量測為例，20 dB 是起始 TX 增益設定。每一組先在 TX 視窗執行第一行，看到 `TX running` 後在 45 秒內到 RX 視窗執行第二行。換條件前等上一輪 TX 結束。兩端的 μ、TX gain、接線標籤要一致。2920 使用 100 MHz 固定時脈及抽取率 250，得到與 2901 相同的 400 ksample/s。

```matlab
txDir = b210_bench("tx","你的2901序號",1,20,"ota-fixed");      % TX 視窗
rxDir = b210_bench("rx","192.168.10.2",1,20,"ota-fixed",25);  % RX 視窗，使用實際 IP
S = readtable(fullfile(rxDir,"summary.csv"));                   % RX 視窗
```

4. 確認 `LockedFrames > 0`、`Bits > 0`，並查看 `ClipFraction`、`OverrunReads` 與 TX 日誌的 `UnderrunFlags`。若無鎖定，先查收發時段、參數、接孔及 2920 位址；若訊號太弱再逐步提高 TX 增益。若有削波則降低增益，固定可用設定後才開始整組對照。

| 實驗 | 固定條件 | 每組要改什麼 | 記錄與判讀 |
| --- | --- | --- | --- |
| 1．功率比與星座 | 位置、方向、TX 與 RX gain 固定；天線用 `ota-fixed`，有線用 `balanced` | μ 依次取 1、4、0.25，兩端各執行一次上例 | 並排各組的 `constellation.png`，比較 `EVMpct`、BER 與逐幀 `EffectivePowerRatio`。空中兩條路徑本來就可能不等強。 |
| 2．第二路數位減幅與補償 | 固定天線位置與兩端增益，使用下方原生 UHD 程式 | 先用 `ota-fixed` 測 μ = 1，再用 `ota-digital-3db-tx2` 分別測 μ = 1 和 0.5。三種條件交錯量測，各擷取三次 | 將每組三次的錯誤位元與有效位元分別加總，再算 BER，並比較 EVM。[實測結果](results/ota_20261208/README.md) |
| 3．BER 對 TX 增益 | 恢復實驗 1 的配置，固定 RX gain | 有線設計矩陣為 μ = 1、4，各跑 TX gain 50、51、52、53、54 dB，共十組。空中請從實驗 1 確認的可用範圍選相同的增益點給兩個 μ，比較時記錄實際設定 | 各格可重複擷取。在 RX 視窗執行下方彙整，保留 `BitErrors`、`Bits`、`NoLockRuns` 和 BER。 |

```matlab
% 在 RX 視窗；輸入實際接線標籤、2920 的序號與固定 RX gain
T = b210_gain_sweep("ota-fixed","你的2920序號",25);
disp(T(ismember(T.Mu,[1 4]),:))
```

掃描程式會彙總相同接收機、標籤、RX 增益與載波的所有紀錄。如果需要獨立的十組曲線，將該次掃描的 `rx_*` 資料夾複製到單獨目錄，並把該目錄當作 `b210_gain_sweep` 的第四個參數。使用三支天線但手邊沒有 3 dB 衰減器時，可先完成實驗 1 和 3；移動天線會同時改變振幅與相位，應另外記為位置對照。

這個實驗對應 Li 等人論文第 V-A 節、表 IV 與圖 4–6。以一台 B210 的兩個 TX 分別送固定公開測試序列，一路是實軸 BPSK，另一路是虛軸 BPSK。另一台 B210 接收疊加結果。改變兩路功率比 μ = α₁/α₂，觀察 QPSK 星座、EVM 與 BER。採用有線合成器與可更換衰減器，讓兩條路徑的振幅差可重複設定。論文的 Location I／II 則使用不同天線位置。[論文](https://doi.org/10.1109/INFOCOM59046.2026.11571212)

## 接線與參數

| 端點 | 連接 |
| --- | --- |
| Alice，B210 第一、二發射通道 | RF A **TX/RX** 與 RF B **TX/RX** 各接一個適用於 915 MHz 的 **50 dB、50 Ω 衰減器**，再以等長同型同軸線連入隔離式雙路功率合成器的兩個輸入 |
| Carol，B210 第一接收通道 | 合成器的共同輸出接 RF A **RX2**；MATLAB 使用通道 1、RX2 端口 |
| 主機 | 建議每台 B210 各用一台主機或獨立 MATLAB 工作階段，以 USB 3 連線。兩端使用相同版本的實驗程式 |

Ettus 列出 B210 每個 TX 端口最高 +20 dBm，RX 端口輸入上限為 −15 dBm。按兩路同相合成、每路實際衰減至少 50 dB 估算，接收端最高約 −27 dBm。實際接線時核對衰減器額定功率、頻段與最小衰減值。TX gain 是裝置的增益設定，單位 dB；絕對輸出功率需要功率計量測。[Ettus B2x0 手冊與端口規格](https://files.ettus.com/manual/page_usrp_b200.html)

載波 915 MHz、符號率 200 ksymbol/s、取樣率 400 ksample/s、每符號 2 點、根升餘弦滾降 0.5。兩個 TX 使用同一硬體增益。數位振幅權重為 √[μ/(1+μ)] 與 √[1/(1+μ)]，平方和固定為 1。20 MHz 主時脈搭配 50 倍插值或抽取。預設 RX 增益為 25 dB。[MathWorks 多通道收發](https://www.mathworks.com/help/comm/usrpradio/ug/multiple-channel-input-and-output.html) · [接收物件與 RX2 選擇](https://www.mathworks.com/help/comm/usrpradio/ug/comm.sdrureceiver-system-object.html)

## 先驗證接收處理

Windows 若可透過 UHD 找到設備，但建立 MATLAB SDRu 物件時缺少 `dsp.CommonSets`，可用 `uhd_capture.c` 控制 2901 與 2920，並以同一個 MATLAB 解碼器分析。以下在本目錄執行，需有 GCC 和 UHD 的 C 標頭與匯入程式庫。

```powershell
gcc -std=c11 -O2 '-IC:/Program Files/UHD/include' uhd_capture.c 'C:/Program Files/UHD/lib/uhd.lib' -o "$env:TEMP/uhd_gcc_capture.exe"
```

```matlab
setenv('PATH', ['C:\Program Files\UHD\bin;' getenv('PATH')])
exe = fullfile(tempdir,'uhd_gcc_capture.exe');
batch = fullfile(pwd,'captures','ota_session');
[S,folder] = uhd_bench_capture(exe,batch,'你的2901序號','2920的IP','2920的序號',1,20,'ota-fixed');
```

此路徑由同一台主機同時控制兩端，兩路傳送各自的公開測試序列。每組固定以 915 MHz、400 ksample/s、RX gain 25 dB 收取 524,288 個連續複數樣本。每個獨立資料夾保留傳送波形、原始接收 I/Q、UHD 日誌與解碼結果。若驅動回報 RX 資料不連續或 TX 串流異常，該次記錄保留於資料夾中並停止分析。

只有天線時，原生 UHD 路徑另提供第二路數位減幅對照。用 `ota-fixed`、μ = 1 取得同批基準；再以 `ota-digital-3db-tx2` 分別測 μ = 1 和 0.5。此標籤使第二通道送入 DAC 前的複數振幅乘上 `10^(-3/20)`，保留第一路與兩路的硬體 TX gain，不再對整組波形正規化。μ = 0.5 使兩路的名義相對功率回到基準附近，但總數位功率仍低於基準。射頻端的插入損耗需要實體衰減器另行量測。

在 MATLAB 切換到本資料夾，執行 `b210_preflight`。加入輸出資料夾參數（例如 `b210_preflight('preflight')`）會產生 CSV 與星座圖。使用已知資料、複數雜訊、頻偏、任意擷取起點，以及分數取樣延遲來驗證接收器。

| 合成 I/Q 條件 | μ | 錯誤位元／已比對位元 | EVM |
| --- | ---: | ---: | ---: |
| 對稱路徑，40 dB 樣本 SNR | 1 | 0／10,240 | 0.73% |
| 對稱路徑，40 dB 樣本 SNR | 4 | 0／10,240 | 33.40% |
| 第二路額外約 3 dB 損耗，40 dB 樣本 SNR | 1 | 0／10,240 | 17.20% |
| 同上，調整功率比 | 0.5 | 0／10,240 | 0.75% |
| 對稱路徑，2 dB 樣本 SNR | 1 | 198／10,240 | 48.55% |

在此正交且低雜訊的合成模型，振幅失衡會使四個點排成矩形，點仍可能落在正確象限。論文圖 6 在其硬體條件下觀察到的 BER，需要以實際通道、接收器和鎖定記錄評估。[完整預檢數據](preflight/synthetic_preflight.csv) · [預檢星座圖](preflight/synthetic_constellations.png)

## 用兩台 B210 擷取一組資料

1. 在兩端各執行 `findsdru`，確認 Platform 為 B210、Status 為 Success，記下各自的 SerialNum。依上表完成有線連接，先用較低的 TX gain 建立連線，觀察鎖定和削波。正式比較時固定 RX gain。
2. TX 主機先執行下方第一行，將序號換成 Alice 的序號。看到 `TX running` 後，在 45 秒內於 RX 主機執行第二行，換成 Carol 的序號。兩端 μ 與 TX gain 須相同。同步字依這兩個數值選擇，以辨識實驗條件。RX 抓取 16 段各 32,768 點的 I/Q，合計約 1.31 秒。

```matlab
txDir = b210_bench("tx", "ALICE_SERIAL", 1, 50, "balanced");      % TX 主機
rxDir = b210_bench("rx", "CAROL_SERIAL", 1, 50, "balanced", 25);  % RX 主機
```

3. 每次執行會在 `captures/` 下建立獨立子資料夾。TX 保存 `tx_log.mat`（傳送批次、underrun 與設定），RX 保存 `iq.mat`（複數原始資料、有效長度、overrun 與設定）、`frames.csv`、`summary.csv`，及鎖定後的 `constellation.png`。將兩端日誌依實際接線、時間和條件配對保留。從 RX 原始資料重算可執行 `b210_analyze_capture(fullfile(rxDir,'iq.mat'))`。

## 量測矩陣

| 目的 | 接線標籤 | μ | TX gain |
| --- | --- | --- | --- |
| 比較平衡路徑的星座 | `balanced`，兩路等長及等衰減 | 1、4、0.25 | 固定同一值 |
| 比較路徑失衡與補償 | `extra-pad-tx2`，在第二路再加 3 dB 衰減 | 1、0.5 | 固定同一值 |
| 重建 BER 對增益曲線 | `balanced` | 1、4 | 各做 50、51、52、53、54 dB |

每格可重複擷取，並保存 TX underrun、RX overrun、鎖定幀數與削波比例。發現削波先降低 RX gain，再以新固定值重做整組。可從每幀的 `EffectivePowerRatio`、`RelativePhaseDeg` 檢查等長線材、通道增益或相對相位的實際差異。一個共同複數增益只校正共同旋轉及尺度，兩路間的幅相差會留在星座上。

在相同實體接線、TX、RX 和 RX gain 的資料夾上執行 `b210_gain_sweep("balanced","CAROL_SERIAL",25)`，可將多次擷取的錯誤位元及分母加總，輸出實測 CSV 和 BER 對 TX gain 的 PNG。更換 TX 或線材後，請另存該批資料，再用第四個參數指定資料夾。

## 讀取結果

2901／2920 的原生 UHD 擷取程式預設以共同的硬體時間啟動兩個 TX 通道；定時擷取的 `summary.csv` 以導頻聯合判決計算 `BER`，另列 `QuadrantBER` 供比較。舊擷取沿用原有象限判決。EVM 以硬判決前的連續樣本計算。[實機配對驗證與重跑指令](results/ota_20261208/timing/README.md)

- 每幀包含重複 Barker 訓練、條件專屬同步字、逐路導頻、256 個已知 QPSK 符號，以及追蹤相位用的尾端導頻。接收器搜尋 ±6 kHz 頻偏，以導頻細估載波偏移，從匹配濾波的取樣點再做分數時序內插。
- 每個鎖定完整幀提供 512 個測試位元。BER = 錯誤位元數／已比對位元數。EVM 是相對於已知單位能量 QPSK 的均方根誤差。每次讀取邊界的殘幀與標示 overrun 的整段資料均排除；彙總結果同時列出沒有鎖定的執行次數。
- `no-frame-lock` 代表沒有可比對的位元，BER 留為 NaN。有鎖定且觀察到零錯誤時，一起報告分母。每幀重複使用同一組測試位元，評估不同實體通道時應重新擷取並記錄接線條件。
