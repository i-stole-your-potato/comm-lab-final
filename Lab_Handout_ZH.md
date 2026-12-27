# 通訊實驗講義｜通道估計誤差如何影響訊號疊加

這個實驗使用兩條 QPSK 空間資料流。Bob 接收原始資料，Carol 嘗試從兩流的疊加結果解出目標符號。完成後，你應能用同一批試次回答三個問題：Alice 算得出控制參數嗎？Carol 解得出目標嗎？Bob 保留多少原始資料？

## 開始前

用 MATLAB 開啟本資料夾，執行 `check_model` 後輸入 `gcc_demo`。選擇方法、SNR、估計誤差、空間相關係數或天線數，再按 **Run simulation**。相同設定與種子可以重現同一批結果。模型預設每區塊 64 個符號。左圖為 Bob 最強資料流等化後的接收點，中圖以顏色區分 Carol 的目標象限，右圖為所有可行符號的無雜訊相位誤差。

## 練習一｜比較兩種控制的代價

將方法設為 No-GCC、SNR 設 15 dB、CSI 設 Ideal、相關係數設 0、天線數設 2，使用 200 個區塊和種子 20261201。依序改為 PC-GCC 和 FC-GCC，每次按 Run。記錄各方法的可行率、傳遞失敗率、Bob 正確位元數及保留流數。

PC 可調整每條流的向量長度，兩條非負加權向量的和只能落在特定角度內。FC 改變一條流的相位，該向量的終點可繞圓移動。請用這兩個幾何圖像解釋為何兩種方法在理想通道下仍有不同的可行率，以及 FC 為何會減少 Bob 的有效流數。

## 練習二｜找出錯誤出在哪一個階段

維持 FC、15 dB 與相同種子，將 CSI 從 Ideal 改為 −20、−10、0 dB。各跑一次。先判讀右圖中跨過 ±45° 的尾端，再對照中央星座與下方的 BER。將方法改成 PC，重做一次。

取一個條件，直接從逐區塊數據算出三個指標。試著用文字解釋分母差異。

```matlab
S = load('results/grid_05.mat');   % NMSE -10 dB
k = find(S.raw.config.snr == 15);
m = find(S.raw.methods == "PC-GCC");
a = S.raw.stats(:,:,m,k);
attempts = S.raw.config.blocks * S.raw.config.symbols;
avail = sum(a(:,S.raw.fields=="available"));
wrongBits = sum(a(:,S.raw.fields=="bitErrorsC"));
wrongSymbols = sum(a(:,S.raw.fields=="symbolErrorsC"));
[avail/attempts, wrongBits/(2*avail), (attempts-avail+wrongSymbols)/attempts]
```

以完整資料檢查，PC 這三個比例分別約為 0.04894、0.15883、0.96425。FC 分別約為 1.00000、0.06790、0.12108。找出一個在可行率上看不見、卻能從傳遞失敗率看見的現象。

## 練習三｜空間相關性與天線數

在 15 dB、NMSE −10 dB 下，將空間相關係數從 0 調到 0.9。Alice 的 TX、Bob 的 RX 和 Carol 的 RX 各從 2 根增至 4 根，Willie 仍用 1 根。兩種設定都只啟用 Bob 通道最強的兩個奇異模式。用 [條件數分組資料](results/condition_quartiles.csv) 比較固定天線數和相關係數下，最低與最高條件數四分位的失敗率。

完整資料在 2×2、ρ = 0.5 時，FC 最低與最高四分位的失敗率約為 9.26% 與 37.77%。思考兩個具有相同相關係數的通道實現，為什麼仍會呈現不同的錯誤率。

## 練習四｜相同平均功率下的分布

開啟 [觀測分布圖](figures/10_observer.png) 與 [矩統計表](results/observer_shape.csv)。每一方法的樣本都除以自己的均方根，故正規化後的平均功率均為 1。以第四矩比較三組資料，並讀取相對 H₀ 的配對差異區間。

在這組固定幾何下，PC 的正規化第四矩略高於 H₀，FC 略低於 H₀。試說明這項結果能回答哪個訊號模型問題，以及換一組通道後，哪些結論需要重新量測。

## 練習五｜從幾何推算 PC 可行率

考慮固定、單位範數且與 Carol 通道獨立的接收向量。給定 Bob 的正交預編碼器和 QPSK 符號，將目標旋轉至正實軸後，兩個有效訊號 $s_i=a_i+jb_i$ 仍為獨立同分布的圓對稱複數高斯變數。當 $b_1b_2<0$，聯立虛部歸零和總功率為 1 兩式，可得

$$
\alpha_1=\frac{b_2^2}{b_1^2+b_2^2},\qquad
\alpha_2=\frac{b_1^2}{b_1^2+b_2^2}.
$$

令 $(b_1,b_2)=r(\cos\theta,\sin\theta)$。角度在整圈均勻，所以 $|\alpha_1-\alpha_2|=|\cos 2\theta|$。每一象限符合上限 $\Delta$ 的角度比例都是 $2\arcsin(\Delta)/\pi$。虛部異號佔兩個象限。給定虛部後，兩個實部仍獨立且對稱，加權實部為正的條件機率為一半。連續模型的零振幅或共線退化事件機率為零。三項相乘得到

$$
P_{\mathrm{feasible}}(\Delta)=\frac{\arcsin\Delta}{2\pi},\qquad 0\leq\Delta\leq1 .
$$

1. 先預測 $\Delta=0,0.3,1$ 的可行率，再查固定濾波器的六個 NMSE 列。估計誤差把每個高斯係數的變異數由 1 改為 $1+\nu$。哪一項角度統計會改變？
2. 固定第一根 RX 與合成通道匹配器使用相同功率限制，後者得到 9.45%。找出此時推導中的哪個獨立性條件失效。[可行率與區塊信賴區間](results/pc_feasibility_theory.csv)

## 練習六｜用同一接收器比較，再驗證 BER 下限

在 MATLAB 進入本資料夾後執行下列程式。前兩張表由本次種子重算，第三張表對照隨附的完整可行率實驗。省略輸出目錄會把結果留在記憶體。完整報告採每格 10,000 個獨立衰落區塊，各區塊 64 個目標。

```matlab
[ber, rx, pc] = run_theory_lab(1000);
disp(rx(rx.NMSE == -Inf, ["Combiner","Method","Feasible","CarolBER","DeliveryFail"]))
disp(ber(ber.NMSE == -10 & isinf(ber.SNR), ...
    ["Method","FeasibleBits","Errors","SimBER","TheoryBER","DifferenceLo","DifferenceHi"]))
% 重建報告的四張 CSV，並比對原 core.csv 中相同試次的整數計數
% run_theory_lab(10000,'results')
```

- **比較接收資源。** 在同一個 `Combiner` 下比較 PC 與 FC，再固定方法比較兩種接收器。通道、訊號、雜訊、總功率與種子均配對。第一根天線僅使用一個輸出，主特徵向量使用 Carol 的兩根天線。用可行率與傳遞失敗率解釋各方法的取捨。[配對對照數據](results/combiner_control.csv)
- **預測每個可行目標的 BER。** 在 i.i.d. 模型 $\hat H=H+E$，$\nu=10^{\mathrm{NMSE}_{\mathrm{dB}}/10}$，理想 CSI 取 $\nu=0$。以 $W=H-\hat H/(1+\nu)$ 計算，可見 $W$ 與 $\hat H$ 的互協方差為零，聯合高斯性給出獨立性。每個 $W_{ij}$ 的變異數為 $\nu/(1+\nu)$。給定估計通道、獨立的 Bob 預編碼器和資料，單位範數的發射向量與接收器投影後仍有相同殘差變異數，因此此步也適用於由估計通道選出的 FC 接收器。
- **對可行振幅取平均。** 令 $a=|f^H\hat Hs|$，$s$ 為已預編碼的單位發射向量。每個 Gray QPSK 位元的判決距離為 $a/[(1+\nu)\sqrt{2}]$，每個實數雜訊分量的標準差為 $\sqrt{[\nu/(1+\nu)+\sigma_n^2]/2}$。以標準常態上尾機率 $Q$ 評估距離與標準差的比值，再逐可行符號平均。將平均振幅先代入非線性的 $Q$ 會得到不同的結果。

$$
P_b(a)=Q\!\left(\frac{a/(1+\nu)}{\sqrt{\nu/(1+\nu)+\sigma_n^2}}\right),\qquad
P_{b,\infty}(a)=Q\!\left(\frac{a}{\sqrt{\nu(1+\nu)}}\right)\quad(\nu>0).
$$

在結果表選 60 dB 與 $+\infty$ 兩列。後者直接在真實通道以零接收雜訊做 I/Q 象限判決。理想 CSI 的解析下限為零。請以區塊配對差的區間解釋模擬和理論的差異，再說明為何跨過 45° 的符號比例與錯誤位元比例可能不同。[BER 與理論數據](results/ber_theory.csv) · [SNR 掃描圖](figures/11_ber_theory.png)

**重算固定 NMSE 下的區間。** 以第四個輸出取得 `[ber,rx,pc,ci] = run_theory_lab(1000)` 的課堂結果。正式報告在三個非零 NMSE 上，每次從 10,000 個獨立衰落區塊有放回抽取同樣數量，重複 2,000 次。第 $j$ 塊記錄錯誤位元 $e_j$、可行位元 $d_j$、理論期望錯誤位元 $t_j$。若區塊被抽中 $w_j$ 次，該次模擬 BER 為 $\sum_j w_j e_j/\sum_j w_j d_j$，模擬減理論的配對差為 $\sum_j w_j(e_j-t_j)/\sum_j w_j d_j$。零可行位元的區塊保留在抽樣母體，整次分母為零的重抽不計入百分位數。用第 2.5 與 97.5 百分位數取得區間。完整六組的 2,000 次重抽均有有效分母。[Bootstrap 結果與種子](results/ber_floor_bootstrap.csv)

以 PC、NMSE −10 dB 的零雜訊列檢查分母。所有區塊合計 8,743 個錯誤、62,640 個有效位元，得到 13.96%。若只對非空區塊各自的 BER 做算術平均，會得到 13.27%，因為可行位元很少的區塊也獲得相同權重。

## 五分鐘展示排練

| 時間 | 操作 | 向聽眾指出的數值或圖形 |
| --- | --- | --- |
| 0:00–1:00 | 從 No-GCC 切至理想 CSI 的 FC，調高 SNR | Bob 星座、Carol 四個目標方向、無雜訊相位 |
| 1:00–2:00 | 在相同樣本切換 PC 與 FC，調低 SNR | 可行率、有效資料流數、保留資料的代價 |
| 2:00–3:00 | 固定 15 dB，將 NMSE 從 −30 掃到 0 dB | 相位尾端、判決邊界、解碼失敗 |
| 3:00–4:00 | 在相同種子下更換方法，將 40 區塊增至 1,000 | 運算時間、實際嘗試次數、短批次與完整估計 |
| 4:00–5:00 | 提高空間相關性，再將天線數從 2 改為 4 | 固定兩條資料流，比較通道幾何與傳遞失敗率 |

[觀看完整示範影片](Demo_ZH.mp4)
