# PULSE｜雙軌道下落式節奏遊戲

第 10 組數位電路期末專題。使用 DE10-Lite（MAX 10 10M50DAF484C7G）與 VGA 螢幕。遊戲以畫面提示節奏，沒有音訊輸出。固定譜面約 34 秒，滿分 **12,700**。

## 上板

1. 將 SW0、SW1 撥至 OFF，接上 VGA、電源與 USB-Blaster。
2. 在 Quartus Prime Lite 18.1 開啟 `pulse.qpf`，執行 Start Compilation。也可在專案根目錄執行 `quartus_sh --flow compile pulse`。
3. 在 Tools → Programmer 選擇 USB-Blaster 和 JTAG，加入 `output_files/pulse.sof`，勾選 Program/Configure，按 Start。此方式斷電後需重新載入。
4. 待機畫面顯示 SW1 PLAY。將 SW1 從 OFF 切到 ON 開始。再次遊玩時先撥回 OFF 再切到 ON。SW0 為高電位重置，遊玩時請保持 OFF。

## 操作與計分

當音符中心到達白線時，左軌按 KEY0，右軌按 KEY1。可同時按，長按只觸發一次。HEX5 到 HEX0 由左至右顯示分數，右側進度條顯示譜面進度。最後一顆音符結算後會顯示 RESULT 並保留分數。

| 音符 | Perfect（距離 ≤ 8 px） | Good（8 < 距離 ≤ 20 px） | 操作 |
| --- | ---: | ---: | --- |
| 青色 NORMAL | +100 | +50 | 對準白線 |
| 紅色 TRAP | −100 | −100 | 放過即可，不算 Miss |
| 金色 BONUS | +200 | +100 | 優先接住 |
| 紫色 HIDDEN | +100 | +50 | 在白線上方 96 px 消失，照原節奏按下 |

窗口外按鍵無效。非陷阱音符漏接為 Miss，得 0 分。同一幀雙軌先合計再將負分歸零。LEDR0、1、2 分別表示左軌 Perfect、Good、Miss 或誤擊陷阱，LEDR3、4、5 對應右軌。

## 電路與譜面

- `pulse.v` 使用單一 50 MHz 時脈。按鍵經兩級同步、約 2 ms 去彈跳及上升緣偵測，事件保留到畫面更新。每兩個週期輸出一個像素，640×480 可視區、800×525 總時序，約 59.52 Hz。於垂直空白區開始時更新遊戲。分數以循序 double dabble 轉成 BCD。字型在 `labels.vh`。
- `game.v` 的 chart 函式以八進位兩位數表示左、右軌。例如 `6'o32` 同時生成左軌獎勵與右軌陷阱。0 休止、1 普通、2 陷阱、3 獎勵、4 隱藏。共 128 個八分音符時槽，每 15 幀一格，約 119 BPM。
- 每軌有 7 個槽位。中心高度為 `60 × 槽位 + 4 × phase`，判定線在 y=396。相鄰音符間隔 60 px，大於完整判定窗口 40 px，故只有槽位 6 能進入窗口。phase 4–14 可擊中，7–11 為 Perfect。最後一幀先判定按鍵才移出，命中即清除。修改速度或間距時須一併調整判定與繪圖。
- `pulse.qsf` 的腳位參照 [DE10-Lite 腳位表](https://github.com/gfm16617/EngrEDU_Website/blob/main/FPGA_Articles/Quartus/DE10_Lite/DE10_pin_assignments.qsf)。`pulse.sdc` 設定 20 ns 主時脈與非同步輸入例外。

### 腳位對照（DE10-Lite）

| 訊號 | 腳位 | 說明 |
| --- | --- | --- |
| `MAX10_CLK1_50` | `PIN_P11` | 50 MHz 系統主時脈 |
| `KEY[0]` / `KEY[1]` | `PIN_B8` / `PIN_A7` | 左軌／右軌按鍵（低電位觸發） |
| `SW[0]` / `SW[1]` | `PIN_C10` / `PIN_C11` | 高電位重置／上升緣開始遊戲 |
| `LEDR[2:0]` | `PIN_A10`, `PIN_A9`, `PIN_A8` | 左軌 Miss/Trap、Good、Perfect 指示 |
| `LEDR[5:3]` | `PIN_C13`, `PIN_D13`, `PIN_B10` | 右軌 Miss/Trap、Good、Perfect 指示 |
| `VGA_HS` / `VGA_VS` | `PIN_N3` / `PIN_N1` | VGA 水平／垂直同步訊號 |
| `VGA_R[3:0]` | `PIN_Y1`, `PIN_Y2`, `PIN_V1`, `PIN_AA1` | VGA 4-bit 紅色通道 |
| `VGA_G[3:0]` | `PIN_R1`, `PIN_R2`, `PIN_T2`, `PIN_W1` | VGA 4-bit 綠色通道 |
| `VGA_B[3:0]` | `PIN_N2`, `PIN_P4`, `PIN_T1`, `PIN_P1` | VGA 4-bit 藍色通道 |
| `HEX5`–`HEX0` | 見 `pulse.qsf` | 六位數十進位分數顯示（低電位點亮） |

## 驗證

在專案根目錄執行 `vsim -c -do sim.do`。ModelSim 會編譯 RTL 和 `tb.sv`，成功時顯示 `PASS: logic, full chart, VGA and board inputs` 並回傳 0。測試以每個週期模擬一幀加速完整譜面，另以頂層電路抽查 VGA。

測試涵蓋判定邊界、長按、重複計分、雙軌加扣分、分數下限、全接與全漏、重新開始、重置、BCD、隱藏效果、同步及消隱。更動譜面時也要更新測試的預期滿分。

音符管理另有 `vsim -c -do sim_notes.do`，只編譯 `game.v` 和 `tb_notes.sv`，成功時顯示 `PASS: spawn, shift, removal and clear`。測試涵蓋生成時機、逐幀移位、命中只清除判定格、待機與無幀時凍結、譜面排空的結束時機，以及重新開始與重置清空軌道。更動譜面時須一併更新其中的抽查時槽與結束幀數。

實機驗收時請確認螢幕能鎖定同步、左右按鍵與 LED 對應正確、HEX 與畫面分數一致，並於遊玩中測試重置與重新開始。
