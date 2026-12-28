# GCC 與 USRP 圖表重現指南

## 在 Windows PowerShell 執行

~~~powershell
Set-Location .\comm-lab-final
python reproduce_all.py --mode plots
~~~

預設為 replay。三種模式都只使用離線資料，不會啟動無線發射。選一種即可。

| 指令 | 模擬部分 | 硬體部分 |
|---|---|---|
| python reproduce_all.py --mode plots | 從既有 results 重畫 | 從 measured.mat 和 CSV 重畫 |
| python reproduce_all.py --mode replay | 從既有 results 重畫並驗算 | 重解 16 次雙路 IQ、檢查標籤、重算配對與增益統計 |
| python reproduce_all.py --mode full | 執行 check_model 和 run_project，含理論比較，再驗算 | 與 replay 相同 |

若缺少 Python 套件，執行 python -m pip install numpy scipy pandas matplotlib pillow。replay 和 full 需要 MATLAB 在 PATH，測試環境為 MATLAB R2026b。第一次可用 Get-Command python,matlab 確認。

## 原始資料

- 保留整份專案。replay 和 full 優先讀取 usrp/captures。若沒有正式第八組目錄，會改從與專案資料夾同層的 USRP_IQ_Captures.zip 解壓至本次輸出資料夾。公開版已附圖集摘要；replay 和 full 仍需另備原始 IQ。
- 52 次既有擷取中，定時比較使用 8 組共 16 次雙路 IQ。程式另外讀取對照組、原始波形、既有逐幀及摘要計數以計算時差、增益和統計區間。並非把每筆控制組都重新解碼。
- 模擬與實測是兩種資料來源。硬體沒有掃描 CSI NMSE 或執行逐符號 PC/FC-GCC，無法單靠 IQ 重現 12 張模擬圖。另做實機量測也不保證得到相同 BER。

## 看結果

每次會在專案下建立獨立的 GCC_replay_ 開頭資料夾。選用 --out 指定其他不存在的資料夾。成功後會顯示 Verified 12 simulation figures + 8 USRP figures 和完整路徑。

- figures 內為 01 至 12 的模擬圖。
- usrp/measured_figures 內為 01 至 08 的實測圖與 overview.png。
- usrp/results/ota_20261208/timing/detectors.csv 內的 BER 為比例，乘 100 才是百分比。八組鎖定幀的定時聯合判決應為 300 / 1,727,488，約 0.0174%。
- 若需互動展示，在專案根目錄的 MATLAB 執行 gcc_demo，或執行 addpath('usrp'); T = usrp_demo("replay"); disp(T)。後者只展示第一組。
- [圖表定義與限制](usrp/measured_figures/README.md)

下列 PowerShell 指令會開啟最近一次預設輸出目錄中的圖。

~~~powershell
$out = Get-ChildItem -Directory -Filter 'GCC_replay_*' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
Invoke-Item (Join-Path $out.FullName 'usrp\measured_figures\overview.png')
Invoke-Item (Join-Path $out.FullName 'figures')
~~~
