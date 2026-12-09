# Super Nailong Bros FPGA

在 Digilent Nexys4 DDR（Artix-7 `XC7A100T-CSG324-1`）上运行的单关 VGA 像素平台游戏。FPGA 负责画面、物理和碰撞。电脑通过 USB-UART 发送键盘输入，并在本地播放背景音乐和音效。

## 准备

接受仓库邀请后，用已登录 GitHub 的 Git 克隆项目：

```bash
git clone https://github.com/fat-Johnnel/super-nailong-bros-fpga.git
cd super-nailong-bros-fpga
```

在仓库根目录执行下文的命令。给板子上电，保持 USB 编程口与电脑连接，VGA 接到显示器。仓库内附带已构建的 [Nexys4 DDR 位流](bitstreams/nexys4ddr-game.bit)，可以直接加载。更新 RTL 后按[重新构建](#重新构建)生成新位流。

两种系统的加载命令都写入 FPGA 的 SRAM。板子断电后，再执行加载命令。

## Windows

在 Windows PowerShell 中执行。需要 Python 3、与 Python 位数匹配的 FTDI D2XX 驱动，以及 Windows 自带的 PowerShell。先关掉正在占用游戏串口的程序。

```powershell
python -B .\program_dragon.py --list
[System.IO.Ports.SerialPort]::GetPortNames()
```

第一条列出 JTAG 的 FTDI 序列号，末尾为 `A`。第二条列出串口，选板子的 USB-UART 端口。分不清时，可在设备管理器的“端口（COM 和 LPT）”里观察拔插板子时哪个端口出现或消失。

替换下一行中的 `YOUR_SERIAL_A` 和 `COM7` 为自己的值。看到 `INIT=1, DONE=1` 后会打开控制窗口。

```powershell
python -B .\program_dragon.py --serial YOUR_SERIAL_A .\bitstreams\nexys4ddr-game.bit; if ($LASTEXITCODE -eq 0) { powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\rescue\play_pc.ps1 -PortName COM7 }
```

## macOS

第一次安装和查询串口：

```bash
brew install openfpgaloader python@3.12
python3.12 -m venv .venv
.venv/bin/python -m pip install -r rescue/requirements.txt
openFPGALoader -b nexys_a7_100 --detect
.venv/bin/python rescue/play_pc.py --list
```

`nexys_a7_100` 是 openFPGALoader 为 Nexys4 DDR 的 100T 版本使用的板名。检测到 Artix-7 后，把下方 `/dev/cu.usbserial-XXXX` 换成列表里板子的实际 USB-UART 路径。若列表有多个设备，比较板子拔插前后的列表，选板子的串口端口。关闭占用该端口的程序再加载。

```bash
openFPGALoader -b nexys_a7_100 bitstreams/nexys4ddr-game.bit && .venv/bin/python rescue/play_pc.py --port /dev/cu.usbserial-XXXX
```

[Homebrew 公式](https://formulae.brew.sh/formula/openfpgaloader) · [openFPGALoader 支持的板卡](https://trabucayre.github.io/openFPGALoader/compatibility/board.html)

## 开始游戏

看板子输出的 VGA 画面，点击电脑上的 **Super Nailong Bros** 控制窗口并保持焦点。按 **←** 或 **→** 从封面开始。**↑** 跳跃，**↓** 下蹲或进管道，**Z** 在第三阶段攻击，**Enter** 重开。封面静音，开始游戏后播放 BGM。击杀音效可与 BGM 同时播放，死亡和通关时暂停 BGM 并播放对应音效。

## 代码结构

| 文件 | 职责 |
| --- | --- |
| [`rescue/dragon.v`](rescue/dragon.v) | FPGA 顶层。连接 100 MHz 时钟、25 MHz 像素时钟、板载输入、UART 和 VGA。 |
| [`rescue/dragon_game.v`](rescue/dragon_game.v)、[`dragon_map.vh`](rescue/dragon_map.vh) | 角色和敌人物理、地图、道具、状态机及通关流程。 |
| [`rescue/dragon_video.v`](rescue/dragon_video.v)、`rescue/*_art.vh` | VGA 渲染、HUD、封面及角色和场景贴图。二阶段源帧表是 [`nailong-stage2-frames.png`](rescue/nailong-stage2-frames.png)，游戏读取 [`stage2_art.vh`](rescue/stage2_art.vh) 里的像素。 |
| [`rescue/dragon_pc_input.v`](rescue/dragon_pc_input.v)、[`dragon_controls.v`](rescue/dragon_controls.v) | USB-UART 键盘与音效协议、板载 PS/2 解码。`dragon_tilt.v` 是早期的加速度计模块，当前顶层未实例化。 |
| [`rescue/play_pc.py`](rescue/play_pc.py)、[`play_pc.ps1`](rescue/play_pc.ps1)、`rescue/*.wav` | 电脑控制窗口和本地音频。Python 版支持 macOS，PowerShell 版供 Windows 使用。 |
| [`program_dragon.py`](program_dragon.py)、[`rescue/dragon.xdc`](rescue/dragon.xdc)、[`rescue/dragon.sdc`](rescue/dragon.sdc) | Windows JTAG 加载工具、引脚和开源工具链的时钟约束。 |
| [`rescue/dragon_tb.v`](rescue/dragon_tb.v)、[`rescue/test_dragon.sh`](rescue/test_dragon.sh) | 游戏逻辑、VGA 和输入、PC 串口的回归仿真。 |

主机串口采用 **115200 8N1**。主机每约 25 ms 发送 `0x80 | held_keys`，位 0 到 5 依次表示左、右、下、跳跃、重开、攻击。板子回送输入确认，以及 `E0–E3`（静音、BGM、通关、死亡）和 `D0–DF`（击杀计数）。

## 重新构建

只游玩或修改电脑端代码，可以直接用随仓库附带的位流。改动 RTL、关卡或烧在 FPGA 内的贴图后需要生成新位流。

### 仿真

安装 Icarus Verilog 后，在 Linux、WSL 或 macOS 终端运行：

```bash
bash rescue/test_dragon.sh
```

macOS 可用 `brew install icarus-verilog`。脚本依次检查玩法、VGA/PS2、UART 控制与音频事件。

### Linux / WSL 开源工具链

准备支持 Artix-7 的 Yosys、`nextpnr-xilinx`、Project X-Ray 的 `fasm2frames` 和 `xc7frames2bit`，把这些命令加入 `PATH`。配置 `XRAY_DATABASE` 为数据库里含 `xc7a100tcsg324-1/part.yaml` 的 `artix7` 目录。普通 OSS CAD Suite 包的 nextpnr 构建可能未包含 Xilinx 后端。

```bash
XRAY_DATABASE=/path/to/prjxray-db/artix7 bash rescue/build_dragon.sh
```

构建产物为 `rescue/dragon.bit`，加载时用它替换部署命令里的 `bitstreams/nexys4ddr-game.bit`。

[nextpnr Xilinx 7 系列工具链](https://github.com/gatecat/nextpnr-xilinx) · [Project X-Ray 数据库](https://github.com/f4pga/prjxray-db)

### Windows / Linux Vivado

安装支持 Artix-7 的 Vivado，在已配置 Vivado 的终端里运行：

```bash
vivado -mode batch -source rescue/build_vivado.tcl
```

布局布线成功后生成 `build/dragon.bit`，时序报告在 `build/timing.txt`。在 Mac 上可以本地编辑源代码、跑仿真，并加载团队在 Windows 或 Linux 上构建出的位流。

[AMD Vivado 命令行文档](https://docs.amd.com/r/en-US/ug835-vivado-tcl-commands/Vivado-IDE-Mode)

## 协作

从 `main` 建分支，修改后运行仿真，再提交 Pull Request。改动 FPGA 逻辑时，附上仿真结果和一次上板验证说明。更新预构建位流时，从本次提交的 RTL 重新生成，再替换 `bitstreams/nexys4ddr-game.bit`。
