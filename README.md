# 非理想通道資訊下的生成式隱蔽通訊

這個專案用 MATLAB 基頻模擬比較 No-GCC、功率控制（PC-GCC）與相位控制（FC-GCC）。在 2×2、15 dB 的實驗中，FC 的設計可行率在六個 CSI 條件下皆為 100%。隨著 NMSE 從理想升到 0 dB，Carol 實際收到錯誤符號或收不到符號的比例從 3.66% 增到 39.82%。

## 重現圖表與現場展示

在專案根目錄執行下列指令，即可使用隨附的模擬與量測摘要重畫 20 張圖。公開版不含原始 IQ，離線重播需自備擷取資料。

~~~powershell
python -m pip install numpy scipy pandas matplotlib pillow
python reproduce_all.py --mode plots
~~~

[重現指南](Reproduce_ZH.md) · [USRP 圖集](usrp/measured_figures/README.md) · [本次導頻混合模擬範例](figures/02_hybrid_live.png)

實機展示請依 [USRP 說明](usrp/README.md) 編譯 UHD 程式，確認天線與 915 MHz 發射設定符合實驗室核准條件。在 MATLAB 設定 tx、ip、rx 為發射端序號、接收端 IP、接收端序號後執行下列指令。輸入 TX 才會發射。

~~~matlab
addpath('usrp')
[T,work] = usrp_demo("live",tx,ip,rx);
disp(T)
~~~

第一個視窗比較實測 BER。第二個視窗使用本次定時導頻的相對振幅與相位模擬 Carol 第一個接收通道。Bob 和 Carol 的第二個通道由 MATLAB 模擬。執行 gcc_usrp_plot(work) 可重畫本次四格圖。

## 執行



```sh
```

在 MATLAB 切換到包含此 README 的資料夾。核心模型和 GUI 使用基本 MATLAB 函式，已在 R2026b Update 1 執行。

```matlab
check_model     % 驗證功率守恆、目標相位、統計分母與重跑結果
gcc_demo        % 開啟互動介面
run_project     % 重算正式資料並寫回此專案的 results/
```

單獨重跑一個條件可以取得摘要、逐區塊統計和星座樣本。

```matlab
c = gcc_config();
c.snr = 15;
c.nmse = -10;
[T, raw, sample] = gcc_sim(c);
disp(T(:,["Method","Available","CarolBER","DeliveryFail","BobCorrectBits"]))
```

重製研究圖與延伸統計表時，在本資料夾執行 `python make_figures.py`。所需 Python 套件為 NumPy、SciPy、pandas、Matplotlib 和 Pillow。全部 CSV 和圖檔都已附上，可直接閱讀。

單獨重做報告的理論比較，在 MATLAB 執行 `run_theory_lab(10000,'results')`，接著以 `python tools/plot_ber_theory.py` 重畫第 11 張圖。使用 `[ber,rx,pc] = run_theory_lab(1000)` 可做短版課堂實驗。可行率表讀取隨附的完整基準資料，BER 與相同接收器對照會重新模擬。[推導、練習與分母說明](Lab_Handout_ZH.md)

## 實驗索引

| 實驗 | 設定 | 主要結果與資料 |
| --- | --- | --- |
| E1 理想通道 | 2×2、SNR 5 至 25 dB、步進 5 dB | 定性復現（Qualitative Reproduction）。原論文圖 7、8 的 GCC 排序在五點皆重現。對照見 [圖 3](figures/03_rate.png)。 |
| E2 估計誤差 | SNR 五點 × NMSE 六點（理想、−40、−30、−20、−10、0 dB） | 每格 640,000 次目標嘗試。[傳遞失敗率熱圖](figures/08_heatmap.png) 與 [有號相位誤差分布](figures/07_phase.png)。 |
| E3 空間相關 | 15 dB、NMSE −10 dB、收發兩端指數型 Kronecker 相關、ρ 取 0、0.5、0.9。各端 2 或 4 根天線，固定兩條活躍資料流 | 兩天線、ρ = 0.9 時 FC 失敗率為 59.95%，四天線為 37.61%。[相關性與增益](figures/09_correlation.png)。 |
| E4 觀測分布 | 固定同一組 Alice–Bob、Alice–Carol、Alice–Willie 通道。15 dB、理想 CSI、10,000 個獨立資料與雜訊區塊 | 每種方法以自身平均接收功率正規化後，PC 與 H₀ 的四階矩差為 +0.00399，FC 為 −0.00455。[分布圖](figures/10_observer.png) 與 [配對區間](results/observer_shape.csv)。 |
| 接收器與限制敏感度 | 理想 CSI、15 dB。改變 PC 的功率差上限，或使用估計有效通道兩欄之和作為匹配濾波器 | 可行率從主設定的 4.87% 改為 25.00%（放寬功率差）或 9.45%（更換濾波器）。[敏感度資料](results/pc_sensitivity.csv)。 |
| PC 可行率解析解 | 固定且與 Carol 通道獨立的接收器，i.i.d. 複數高斯通道 | arcsin(Δ)/(2π) 在 Δ = 0.3 時給出 4.8493%，在 Δ = 1 時為 25%。[六個 NMSE 的區塊區間](results/pc_feasibility_theory.csv) |
| 相同接收器對照 | 15 dB，理想 CSI 與 NMSE −10 dB。兩法各自使用第一根天線及同一個雙天線主特徵向量 | 理想 CSI、共同第一天線時，PC／FC 可行率為 4.87%／60.54%。共同雙天線主特徵向量時為 2.59%／100%。[八組配對結果](results/combiner_control.csv) |
| CSI 誤差下限 | 理想、−20、−10、0 dB NMSE，各八個有限 SNR 點，另直接對真實通道作零雜訊判決 | NMSE −10 dB 下 PC、FC 的理論下限分別為 13.91%、5.32%，零雜訊模擬分別為 13.96%、5.36%。[計數與配對差區間](results/ber_theory.csv) |
| 固定 NMSE 的條件式 BER 區間 | i.i.d. 高斯通道與誤差，三種非零 NMSE，各做 2,000 次整區塊配對 bootstrap | 以每次重抽的總錯誤位元除以總可行位元，再求百分位區間。六組模擬與理論的配對差區間均含零。[Bootstrap 區間](results/ber_floor_bootstrap.csv) |
| 高 SNR 精度 | 將 25 dB 理想基準延長到 50,000 區塊，共 320 萬次符號嘗試 | FC 保留流在 640 萬個 Bob 位元中觀察到零錯誤。按區塊估計的單側 95% BER 上界為 0.0060%。[加長實驗](results/high_snr.csv)。 |

## 模型與指標的讀法

- Bob 通道的兩個最強右奇異向量構成預編碼器。2×2 時使用全部模式，4×4 時仍只傳兩流。Bob 使用理想 CSI。複數標準高斯通道元素及估計誤差均依指定功率正規化。總發射功率為 1。SNR 定義為總發射功率除以單一複數接收維度的雜訊變異數。
- PC 主設定以 Carol 的第一根天線作為固定單位合併向量。依估計通道計算非負振幅，對齊目標相位，兩流功率比例差上限採用論文第 IV-A 節討論的 0.3。無解時，Bob 回到等功率傳輸。FC 選擇 Bob 較弱的活躍流犧牲，用 η = 1 的 Hermitian 差矩陣主特徵向量合併，解析求圓與目標射線的外側交點。這些選擇會影響速率的絕對值。
- `Feasible` 的分母是所有 Carol 目標嘗試。`CarolBER` 的分母是可行符號攜帶的位元。`DeliveryFail` 把無法生成或解錯的目標符號除以所有嘗試。`PhaseCross` 表示可行符號在真實、無雜訊通道中偏離目標方向超過 45° 的比例。No-GCC 的 Carol 指標標為 NaN。
- `RateC` 是每次嘗試的高斯輸入速率指標，無解計零。`RateB` 對保留的 Bob 資料流加總。`BobCorrectBits` 是每次通道使用的正確原始位元數。`GainC` 是可行符號在真實通道合併後的平均無雜訊功率。
- `ErrorMagnitude` 計算可行樣本的平均預測偏差大小，`ErrorBound` 為對應範數上界的平均。收發向量範數皆為 1，每個樣本皆檢查偏差是否超過估計誤差矩陣的譜範數。所有正式情境均記錄到零次違反（數值容差 1e−9）。
- `Lo`、`Hi` 是按獨立區塊估計的比率 95% 區間。一般情況使用比率估計的區塊影響量與常態近似。固定分母下如遇零或全數事件，以獨立區塊「至少一次事件」機率的單側精確上界作保守界限。對於端點上的條件式指標，分母隨可行率變動，因此將區塊事件機率的精確上界與 Hoeffding 分母下界合併，兩側各分配 2.5% 誤差機率。同一衰落區塊內的 64 個符號共用通道。
- 固定幾何觀測實驗在可重播的一次通道抽樣上比較二、四階矩。全資料矩使用 640,000 次觀測。圖中的經驗累積分布使用前 48 個區塊，散點圖再抽樣。配對區間保留共同樣本相關性。這項分析的外推範圍是該幾何與指定訊號模型。

## 原始資料與重播

`grid_01.mat` 至 `grid_06.mat` 依理想、−40、−30、−20、−10、0 dB 排列。每個 MAT 檔的 `raw.config` 記錄種子及設定，`raw.stats` 的維度依序為區塊、統計欄位、方法、SNR。`raw.fields` 和 `raw.methods` 提供欄名；`raw.condition` 與 `raw.phaseCounts` 保存條件數和相位直方圖。`sample` 保留首個 SNR 下最多 48 個區塊的示例接收樣本；完整試次可依 `raw.config` 重新產生。高精度實驗延續同一種子的樣本序列，勿將其與首批 10,000 區塊相加。


執行 `python tools/verify_results.py` 可從全部核心區塊記錄獨立重算分母、速率、BER 與傳遞失敗率，並以相同通道奇異值推算 QPSK 的條件式理論 BER。五個 SNR 點的普通傳輸模擬與理論平均差距均小於 1.4 個配對標準誤。


## 研究依據

Z. Li et al., “Generative Covert Communication: Leveraging Signal Coupling for Secret Data Transmission,” IEEE INFOCOM 2026。對照第 III、IV 節的控制方法及圖 7、8 的主要趨勢。[論文 DOI](https://doi.org/10.1109/INFOCOM59046.2026.11571212)

## CSIR only 雙路傳輸基準

發射端不使用 CSI，兩條路徑各傳送 I 或 Q 位元。單天線接收端使用含高斯估計誤差的 CSI，在同一批樣本上比較象限判決和聯合判決。模擬假設兩路已同步，沒有額外的 GCC 訊息。NMSE 只影響接收端。

~~~matlab
app = gcc_demo;
app.setCase('CSIR only',15,-10,0,2,500,20261201);
check_csir
~~~
